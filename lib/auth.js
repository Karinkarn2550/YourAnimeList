// Everything about "who is making this request?" lives here.
//
//  1. At login the server makes a random TOKEN and puts it in an HttpOnly cookie.
//  2. The database stores only the SHA-256 HASH of that token (table UserSession).
//  3. On every /api request, attachUser() reads the cookie, asks the database
//     "whose session is this?" and sets req.user (or leaves it null for guests).
//  4. requireAuth / requireRole() then guard the routes that need a login.
//
// No extra npm packages are needed: only Node's built-in crypto.
const crypto = require('crypto');
const db = require('../db');

const COOKIE_NAME = 'yal_session';
const SESSION_MINUTES = Number(process.env.SESSION_MINUTES) || 12 * 60;           // normal login: 12 hours
const REMEMBER_MINUTES = Number(process.env.REMEMBER_MINUTES) || 30 * 24 * 60;    // "remember me": 30 days
// Set COOKIE_SECURE=true in .env when the site is served over HTTPS.
const COOKIE_SECURE = String(process.env.COOKIE_SECURE).toLowerCase() === 'true';

const cookieOptions = (res, extra = {}) => ({
  httpOnly: true,          // JavaScript in the page can NOT read the cookie (protects against stolen sessions)
  sameSite: 'lax',         // the browser does not send it on cross-site POST requests (CSRF protection)
  secure: COOKIE_SECURE || Boolean(res.req && res.req.secure),
  path: '/',
  ...extra
});

// ---------------------------------------------------------------- small helpers
function parseCookies(header) {
  const out = {};
  if (!header) return out;
  for (const part of String(header).split(';')) {
    const i = part.indexOf('=');
    if (i < 0) continue;
    const name = part.slice(0, i).trim();
    let value = part.slice(i + 1).trim();
    if (value.startsWith('"') && value.endsWith('"')) value = value.slice(1, -1);
    try { out[name] = decodeURIComponent(value); } catch (e) { out[name] = value; }
  }
  return out;
}

const newToken = () => crypto.randomBytes(32).toString('base64url');
const hashToken = (token) => crypto.createHash('sha256').update(String(token)).digest('hex');

function clientIp(req) {
  const ip = String(req.ip || (req.socket && req.socket.remoteAddress) || '');
  return ip.replace(/^::ffff:/, '').slice(0, 45) || null;
}
const userAgent = (req) => String(req.get('user-agent') || '').slice(0, 255) || null;

// A CALL that returns one result set gives [rows, okPacket]; one without gives just an okPacket.
function firstRow(result) {
  return Array.isArray(result) && Array.isArray(result[0]) ? result[0][0] : undefined;
}

// What the browser is allowed to know about an account (never the password hash)
function publicUser(a) {
  return {
    account_id: a.account_id,
    username: a.username,
    email: a.email,
    account_type: a.account_type,
    account_status: a.account_status,
    admin_level: a.admin_level == null ? null : a.admin_level,
    session_expires_at: a.session_expires_at || null
  };
}

// ---------------------------------------------------------------- password rules
const COMMON_PASSWORDS = new Set(['password', 'password1', 'password123', '12345678', '123456789', 'qwerty123', '11111111', 'iloveyou1']);
function validatePassword(password, username = '') {
  if (typeof password !== 'string' || !password) return 'Password is required.';
  if (password.length < 8) return 'Password must be at least 8 characters long.';
  if (Buffer.byteLength(password, 'utf8') > 72) return 'Password is too long (72 bytes at most).';
  if (!/[A-Za-z]/.test(password) || !/\d/.test(password)) return 'Password must contain at least one letter and one number.';
  if (username && password.toLowerCase() === String(username).toLowerCase()) return 'Password must not be the same as the username.';
  if (COMMON_PASSWORDS.has(password.toLowerCase())) return 'That password is too common. Please choose another one.';
  return null;
}

// ---------------------------------------------------------------- sessions
// Creates the session row + sets the cookie. remember=true -> 30-day cookie, otherwise 12 hours
// and the cookie disappears when the browser is closed.
async function startSession(req, res, accountId, remember = false) {
  const token = newToken();
  const tokenHash = hashToken(token);
  const minutes = remember ? REMEMBER_MINUTES : SESSION_MINUTES;
  await db.query('CALL CreateSession(?, ?, ?, ?, ?)', [accountId, tokenHash, minutes, clientIp(req), userAgent(req)]);
  res.cookie(COOKIE_NAME, token, cookieOptions(res, remember ? { maxAge: minutes * 60 * 1000 } : {}));
  return { tokenHash, minutes };
}

function clearSessionCookie(res) {
  res.clearCookie(COOKIE_NAME, cookieOptions(res));
}

// ---------------------------------------------------------------- middleware
// Runs on every /api request. Sets req.user (null for guests).
async function attachUser(req, res, next) {
  req.user = null;
  req.sessionTokenHash = null;
  try {
    const token = parseCookies(req.headers.cookie)[COOKIE_NAME];
    if (!token || token.length > 200) return next();

    const tokenHash = hashToken(token);
    const [result] = await db.query('CALL GetSessionAccount(?)', [tokenHash]);
    const row = firstRow(result);

    if (row) {
      req.user = publicUser(row);
      req.sessionTokenHash = tokenHash;
    } else {
      clearSessionCookie(res);       // expired, logged out elsewhere, or banned: forget the stale cookie
    }
    next();
  } catch (err) {
    next(err);
  }
}

function requireAuth(req, res, next) {
  if (!req.user) {
    return res.status(401).json({ error: 'Please log in to continue.', code: 'AUTH_REQUIRED' });
  }
  next();
}

// requireRole('Admin')  or  requireRole('Admin', 'Developer')
function requireRole(...roles) {
  return (req, res, next) => {
    if (!req.user) {
      return res.status(401).json({ error: 'Please log in to continue.', code: 'AUTH_REQUIRED' });
    }
    if (!roles.includes(req.user.account_type)) {
      return res.status(403).json({
        error: `This action needs a ${roles.join(' or ')} account.`,
        code: 'FORBIDDEN'
      });
    }
    next();
  };
}

// Blocks requests that a browser sends from ANOTHER website (extra CSRF protection).
// Tools such as curl/Postman send no Origin header and are not affected.
const ALLOWED_ORIGINS = String(process.env.ALLOWED_ORIGINS || '').split(',').map(s => s.trim()).filter(Boolean);
function checkOrigin(req, res, next) {
  if (req.method === 'GET' || req.method === 'HEAD' || req.method === 'OPTIONS') return next();
  const origin = req.get('origin');
  if (!origin) return next();
  try {
    if (new URL(origin).host === req.get('host') || ALLOWED_ORIGINS.includes(origin)) return next();
  } catch (e) { /* fall through */ }
  return res.status(403).json({ error: 'Cross-site requests are not allowed.', code: 'BAD_ORIGIN' });
}

function securityHeaders(req, res, next) {
  res.set('X-Content-Type-Options', 'nosniff');
  res.set('X-Frame-Options', 'DENY');
  res.set('Referrer-Policy', 'same-origin');
  next();
}

// API answers depend on who is logged in, so browsers/proxies must never cache them.
function noStore(req, res, next) {
  res.set('Cache-Control', 'no-store');
  next();
}

module.exports = {
  COOKIE_NAME, SESSION_MINUTES, REMEMBER_MINUTES,
  parseCookies, hashToken, clientIp, firstRow, publicUser, validatePassword,
  startSession, clearSessionCookie,
  attachUser, requireAuth, requireRole, checkOrigin, securityHeaders, noStore
};