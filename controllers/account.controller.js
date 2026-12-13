const db = require('../db');
const bcrypt = require('bcrypt');
const { validatePassword, startSession } = require('../lib/auth');

const ACCOUNT_TYPES = ['Viewer', 'Admin', 'Developer'];
const USERNAME_RE = /^[A-Za-z0-9_.-]{3,50}$/;
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

// GET /api/account  (Admins only)  - every account, no password hashes, with a little activity info.
exports.listAccounts = async (req, res, next) => {
  try {
    const [rows] = await db.query(`
      SELECT a.account_id, a.username, a.email, a.account_type, a.account_status,
             ad.admin_level,
             (SELECT COUNT(*) FROM Review   r WHERE r.viewer_id = a.account_id) AS review_count,
             (SELECT COUNT(*) FROM Bookmark b WHERE b.viewer_id = a.account_id) AS bookmark_count
      FROM Account a
      LEFT JOIN Admin ad ON ad.admin_id = a.account_id
      ORDER BY a.account_id
    `);
    res.json({ success: true, data: rows });
  } catch (err) {
    next(err);
  }
};

// POST /api/account/register
//  * a guest signs up as a Viewer and is logged in straight away
//  * an Admin (logged in) can create Viewer / Admin / Developer accounts; the Admin stays logged in as themselves
//  * any other logged-in user must log out first
exports.registerAccount = async (req, res, next) => {
  try {
    const {
      username, password, email, account_type = 'Viewer',
      birthday, admin_level, dev_key
    } = req.body;
    const actor = req.user;

    const name = String(username ?? '').trim();
    const mail = String(email ?? '').trim();

    if (!USERNAME_RE.test(name)) {
      return res.status(400).json({ error: 'Username must be 3-50 characters: letters, numbers, dot, dash or underscore.' });
    }
    if (!EMAIL_RE.test(mail) || mail.length > 150) {
      return res.status(400).json({ error: 'Please enter a valid email address.' });
    }
    const passwordProblem = validatePassword(password, name);
    if (passwordProblem) {
      return res.status(400).json({ error: passwordProblem });
    }
    if (!ACCOUNT_TYPES.includes(account_type)) {
      return res.status(400).json({ error: 'Invalid account type.' });
    }
    if (birthday) {
      const d = new Date(`${birthday}T00:00:00`);
      if (!/^\d{4}-\d{2}-\d{2}$/.test(birthday) || Number.isNaN(d.getTime()) || d > new Date()) {
        return res.status(400).json({ error: 'Birthday must be a valid date in the past.' });
      }
    }

    if (actor && actor.account_type !== 'Admin') {
      return res.status(403).json({ error: 'You are already logged in. Log out first to create another account.' });
    }
    if (account_type !== 'Viewer' && !(actor && actor.account_type === 'Admin')) {
      return res.status(403).json({ error: 'Only a logged-in Admin can create Admin or Developer accounts.' });
    }

    let level = null;
    let devKey = null;
    if (account_type === 'Admin') {
      level = Number(admin_level) || 1;
      if (!Number.isInteger(level) || level < 1 || level > 99) {
        return res.status(400).json({ error: 'Admin level must be a whole number from 1 to 99.' });
      }
    } else if (account_type === 'Developer') {
      devKey = String(dev_key ?? '').trim();
      if (!devKey || devKey.length > 100) {
        return res.status(400).json({ error: 'A developer key (up to 100 characters) is required.' });
      }
    }

    const hash = await bcrypt.hash(password, 10);
    const [result] = await db.query(`CALL CreateAccount(?, ?, ?, ?, ?, ?, ?)`, [
      name, hash, mail, account_type, birthday || null, level, devKey
    ]);
    const accountId = result[0][0].account_id;

    // A guest who just signed up is logged in right away
    let loggedIn = false;
    if (!actor) {
      await startSession(req, res, accountId, false);
      loggedIn = true;
    }

    res.status(201).json({
      success: true,
      message: 'Account created successfully',
      data: {
        account_id: accountId,
        username: name,
        email: mail,
        account_type,
        account_status: 'Active',
        admin_level: account_type === 'Admin' ? level : null,
        logged_in: loggedIn
      }
    });
  } catch (err) {
    if (err.errno === 1062) {
      const text = String(err.sqlMessage || err.message);
      let message = 'That username is already taken.';
      if (text.includes('uq_account_email')) message = 'That email is already registered.';
      if (text.includes('uq_developer_dev_key')) message = 'That developer key is already in use.';
      return res.status(409).json({ error: message });
    }
    next(err);
  }
};

// GET /api/account/:id  - your own account, or any account if you are an Admin
exports.getAccountById = async (req, res, next) => {
  try {
    const id = Number(req.params.id);
    if (!Number.isInteger(id) || id < 1) {
      return res.status(400).json({ error: 'Invalid account id.' });
    }
    if (req.user.account_type !== 'Admin' && id !== req.user.account_id) {
      return res.status(403).json({ error: 'You can only view your own account.', code: 'FORBIDDEN' });
    }

    const [rows] = await db.query(`
      SELECT a.account_id, a.username, a.email, a.account_type, a.account_status,
             DATE_FORMAT(a.birthday, '%Y-%m-%d') AS birthday,
             v.favorite_genre_id, v.favorite_anime_id, g.genre_name AS favorite_genre,
             an.title AS favorite_anime
      FROM Account a
      LEFT JOIN Viewer v ON v.viewer_id = a.account_id
      LEFT JOIN Genre g ON g.genre_id = v.favorite_genre_id
      LEFT JOIN Anime an ON an.anime_id = v.favorite_anime_id
      WHERE a.account_id = ?
    `, [id]);

    if (!rows.length) return res.status(404).json({ success: false, message: 'Account not found' });
    res.json({ success: true, data: rows[0] });
  } catch (err) {
    next(err);
  }
};

// '' / null / undefined -> null (clear the favorite); a positive whole number -> that id; anything else -> false (invalid)
function toFavoriteId(value) {
  if (value === '' || value === null || value === undefined) return null;
  const n = Number(value);
  return Number.isInteger(n) && n > 0 ? n : false;
}

// PUT /api/account/:id  { email?, birthday?, favorite_genre_id?, favorite_anime_id? }
// You can only change YOUR OWN account. Only the fields that are sent are changed.
exports.updateViewerProfile = async (req, res, next) => {
  try {
    const id = Number(req.params.id);
    if (!Number.isInteger(id) || id !== req.user.account_id) {
      return res.status(403).json({ error: 'You can only change your own profile.', code: 'FORBIDDEN' });
    }

    const body = req.body || {};
    const has = (k) => Object.prototype.hasOwnProperty.call(body, k);

    if (has('email')) {
      const mail = String(body.email ?? '').trim();
      if (!EMAIL_RE.test(mail) || mail.length > 150) {
        return res.status(400).json({ error: 'Please enter a valid email address.' });
      }
      await db.query(`UPDATE Account SET email = ? WHERE account_id = ?`, [mail, id]);
    }

    if (has('birthday')) {
      const b = body.birthday ? String(body.birthday) : null;
      if (b) {
        const d = new Date(`${b}T00:00:00`);
        if (!/^\d{4}-\d{2}-\d{2}$/.test(b) || Number.isNaN(d.getTime()) || d > new Date()) {
          return res.status(400).json({ error: 'Birthday must be a valid date in the past.' });
        }
      }
      await db.query(`UPDATE Account SET birthday = ? WHERE account_id = ?`, [b, id]);
    }

    // Favorite genre / favorite anime (Viewers only). '' or null clears the choice.
    if (req.user.account_type === 'Viewer' && (has('favorite_genre_id') || has('favorite_anime_id'))) {
      const genreId = has('favorite_genre_id') ? toFavoriteId(body.favorite_genre_id) : undefined;
      const animeId = has('favorite_anime_id') ? toFavoriteId(body.favorite_anime_id) : undefined;

      if (genreId === false || animeId === false) {
        return res.status(400).json({ error: 'Please choose a valid favorite genre and favorite anime.' });
      }
      if (genreId) {
        const [found] = await db.query('SELECT 1 FROM Genre WHERE genre_id = ?', [genreId]);
        if (!found.length) return res.status(400).json({ error: 'That genre does not exist.' });
      }
      if (animeId) {
        const [found] = await db.query('SELECT 1 FROM Anime WHERE anime_id = ? AND is_deleted = FALSE', [animeId]);
        if (!found.length) return res.status(400).json({ error: 'That anime is not available.' });
      }

      await db.query(`
        UPDATE Viewer
        SET favorite_genre_id = IF(?, ?, favorite_genre_id),
            favorite_anime_id = IF(?, ?, favorite_anime_id)
        WHERE viewer_id = ?
      `, [genreId !== undefined ? 1 : 0, genreId ?? null,
          animeId !== undefined ? 1 : 0, animeId ?? null, id]);
    }

    res.json({ success: true, message: 'Profile updated' });
  } catch (err) {
    if (err.errno === 1062) {
      return res.status(409).json({ error: 'That email is already registered.' });
    }
    next(err);
  }
};

// PUT /api/account/:id/status  { status: 'Active' | 'Banned' }   (Admins only)
// The acting Admin is the logged-in account. A trigger in the database ends a banned
// account's sessions immediately.
exports.updateAccountStatus = async (req, res, next) => {
  try {
    const id = Number(req.params.id);
    const { status } = req.body;

    if (!Number.isInteger(id) || id < 1) {
      return res.status(400).json({ error: 'Invalid account id.' });
    }
    if (!['Active', 'Banned'].includes(status)) {
      return res.status(400).json({ error: "Status must be 'Active' or 'Banned'." });
    }

    const [result] = await db.query(`CALL SetAccountStatus(?, ?, ?)`, [req.user.account_id, id, status]);
    res.json({
      success: true,
      message: `Account status set to ${status}`,
      data: result[0][0]
    });
  } catch (err) {
    next(err);
  }
};