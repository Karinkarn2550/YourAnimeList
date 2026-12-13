const bcrypt = require('bcrypt');
const db = require('../db');
const {
  clientIp, firstRow, publicUser, validatePassword,
  startSession, clearSessionCookie
} = require('../lib/auth');

// Slow down password guessing (counted in the LoginAttempt table)
const MAX_FAILS_PER_ACCOUNT = 5;      // wrong tries for one username / e-mail ...
const MAX_FAILS_PER_IP = 20;          // ... or from one IP address ...
const WINDOW_MINUTES = 15;            // ... within this many minutes = temporarily locked

// A real bcrypt hash of a random password. When the username does not exist we still
// compare against it, so "unknown user" and "wrong password" take the same time.
const DECOY_HASH = '$2b$10$lNgZ2Z5z.qcqWtpmdg.S7.wFy0E5QdQwY6KJtUKmkdE8ddN4xbhIy';

const waitText = (seconds) => {
  const minutes = Math.ceil(seconds / 60);
  return minutes <= 1 ? 'about a minute' : `${minutes} minutes`;
};

// Is this key (username/e-mail or "pwchange:<id>") or IP locked right now?
async function lockStatus(key, ip) {
  const [result] = await db.query('CALL GetLoginThrottle(?, ?, ?)', [key, ip, WINDOW_MINUTES]);
  const t = firstRow(result) || {};
  const keyLocked = Number(t.identifier_failures) >= MAX_FAILS_PER_ACCOUNT;
  const ipLocked = Number(t.ip_failures) >= MAX_FAILS_PER_IP;
  const wait = Math.max(
    keyLocked ? Number(t.identifier_retry_seconds) : 0,
    ipLocked ? Number(t.ip_retry_seconds) : 0,
    1
  );
  return { locked: keyLocked || ipLocked, wait };
}

const sendLocked = (res, wait) => {
  res.set('Retry-After', String(wait));
  return res.status(429).json({
    error: `Too many failed attempts. Please try again in ${waitText(wait)}.`,
    code: 'TOO_MANY_ATTEMPTS',
    retry_after_seconds: wait
  });
};

const recordAttempt = (key, accountId, success, ip) =>
  db.query('CALL RecordLoginAttempt(?, ?, ?, ?)', [key, accountId || null, success ? 1 : 0, ip]);

// POST /api/auth/login   { username (or e-mail), password, remember }
exports.login = async (req, res, next) => {
  try {
    const identifier = String(req.body.username ?? req.body.identifier ?? '').trim();
    const password = typeof req.body.password === 'string' ? req.body.password : '';
    const remember = req.body.remember === true;

    if (!identifier || !password) {
      return res.status(400).json({ error: 'Please enter your username (or e-mail) and your password.', code: 'MISSING_FIELDS' });
    }
    if (identifier.length > 150 || password.length > 128) {
      return res.status(400).json({ error: 'The username or password is too long.', code: 'TOO_LONG' });
    }

    const key = identifier.toLowerCase();
    const ip = clientIp(req);

    const lock = await lockStatus(key, ip);
    if (lock.locked) return sendLocked(res, lock.wait);

    const [found] = await db.query('CALL GetLoginAccount(?)', [identifier]);
    const account = firstRow(found);

    const stored = account ? String(account.password_hash || '') : '';
    const validHash = stored.startsWith('$2');
    if (account && !validHash) {
      console.warn(`[login] Account "${account.username}" has no bcrypt password hash. Re-create it, or run: node make_password_hash.js "<password>"`);
    }

    const passwordOk = await bcrypt.compare(password, validHash ? stored : DECOY_HASH);

    if (!account || !validHash || !passwordOk) {
      await recordAttempt(key, account && account.account_id, false, ip);
      // Same answer for "no such user" and "wrong password" (does not reveal which usernames exist)
      return res.status(401).json({ error: 'Invalid username or password.', code: 'BAD_CREDENTIALS' });
    }

    // The password is right. Only NOW tell the person if the account is banned.
    if (account.account_status !== 'Active') {
      await recordAttempt(key, account.account_id, false, ip);
      return res.status(403).json({ error: 'This account has been banned. Please contact an administrator.', code: 'ACCOUNT_BANNED' });
    }

    await recordAttempt(key, account.account_id, true, ip);

    // log this browser out of any older session first, then start a fresh one
    if (req.sessionTokenHash) await db.query('CALL DestroySession(?)', [req.sessionTokenHash]);
    await startSession(req, res, account.account_id, remember);

    res.json({ success: true, message: 'Logged in', data: publicUser(account) });
  } catch (err) {
    next(err);
  }
};

// POST /api/auth/logout  - always succeeds (logging out twice is fine)
exports.logout = async (req, res, next) => {
  try {
    if (req.sessionTokenHash) await db.query('CALL DestroySession(?)', [req.sessionTokenHash]);
    clearSessionCookie(res);
    res.json({ success: true, message: 'Logged out' });
  } catch (err) {
    next(err);
  }
};

// POST /api/auth/logout-all  - ends every session of this account (all devices, including this one)
exports.logoutEverywhere = async (req, res, next) => {
  try {
    const [result] = await db.query('CALL DestroyAccountSessions(?, NULL)', [req.user.account_id]);
    clearSessionCookie(res);
    const row = firstRow(result);
    res.json({ success: true, message: 'Logged out on all devices', sessions_removed: row ? Number(row.sessions_removed) : 0 });
  } catch (err) {
    next(err);
  }
};

// GET /api/auth/me  - who am I?  (data is null for guests: that is not an error)
exports.me = (req, res) => {
  res.json({ success: true, data: req.user ? publicUser(req.user) : null });
};

// PUT /api/auth/password  { current_password, new_password }
exports.changePassword = async (req, res, next) => {
  try {
    const { current_password, new_password } = req.body;
    if (typeof current_password !== 'string' || !current_password) {
      return res.status(400).json({ error: 'Please enter your current password.', code: 'MISSING_FIELDS' });
    }

    const problem = validatePassword(new_password, req.user.username);
    if (problem) return res.status(400).json({ error: problem, code: 'WEAK_PASSWORD' });

    const key = `pwchange:${req.user.account_id}`;
    const ip = clientIp(req);
    const lock = await lockStatus(key, ip);
    if (lock.locked) return sendLocked(res, lock.wait);

    const [rows] = await db.query('SELECT password_hash FROM Account WHERE account_id = ?', [req.user.account_id]);
    const currentOk = rows.length && await bcrypt.compare(current_password, String(rows[0].password_hash));
    if (!currentOk) {
      await recordAttempt(key, req.user.account_id, false, ip);
      return res.status(400).json({ error: 'Your current password is not correct.', code: 'BAD_CURRENT_PASSWORD' });
    }
    if (new_password === current_password) {
      return res.status(400).json({ error: 'The new password must be different from the current one.', code: 'SAME_PASSWORD' });
    }

    const newHash = await bcrypt.hash(new_password, 10);
    await db.query('CALL ChangePassword(?, ?, ?)', [req.user.account_id, newHash, req.sessionTokenHash]);
    await recordAttempt(key, req.user.account_id, true, ip);

    res.json({ success: true, message: 'Password changed. Your other devices were logged out.' });
  } catch (err) {
    next(err);
  }
};