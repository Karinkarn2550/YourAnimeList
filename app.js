const express = require('express');
const cors = require('cors');
const path = require('path');
require('dotenv').config();

const {
  attachUser, checkOrigin, securityHeaders, noStore
} = require('./lib/auth');

const authRoutes = require('./routes/auth.routes');
const animeRoutes = require('./routes/anime.routes');
const accountRoutes = require('./routes/account.routes');
const bookmarksRoutes = require('./routes/bookmarks.routes');
const reviewsRoutes = require('./routes/reviews.routes');
const studiosRoutes = require('./routes/studios.routes');
const genresRoutes = require('./routes/genres.routes');
const systemRoutes = require('./routes/system.routes');

const app = express();
const PORT = process.env.PORT || 3000;

app.disable('x-powered-by');
// Behind a reverse proxy (nginx, Render, ...)? Set TRUST_PROXY=true in .env so req.ip is the visitor's address.
// if (process.env.TRUST_PROXY) {
//   app.set('trust proxy', process.env.TRUST_PROXY === 'true' ? 1 : process.env.TRUST_PROXY);
// }
// The hub serves the site over HTTPS through a proxy, so Express must trust it (req.ip, req.secure).
app.set('trust proxy', 1);

app.use(securityHeaders);
// The website is served by this same server, so cross-origin access is OFF by default.
// To allow another site (for example a separate front-end), set CORS_ORIGIN=http://localhost:5500 in .env
app.use(cors({
  origin: process.env.CORS_ORIGIN ? process.env.CORS_ORIGIN.split(',').map(s => s.trim()) : false,
  credentials: true
}));
app.use(express.json());
app.use(express.urlencoded({ extended: true }));

// Serve Static Frontend
app.use(express.static(path.join(__dirname, 'public')));

// Every /api request: never cached, rejects other websites' POSTs, and works out who is logged in (req.user)
app.use('/api', noStore, checkOrigin, attachUser);

// API Routes
app.use('/api/auth', authRoutes);
app.use('/api/anime', animeRoutes);
app.use('/api/account', accountRoutes);
app.use('/api/bookmarks', bookmarksRoutes);
app.use('/api/reviews', reviewsRoutes);
app.use('/api/studios', studiosRoutes);
app.use('/api/genres', genresRoutes);
app.use('/api/system', systemRoutes);

// Any other /api/... address is a mistake: answer with JSON, not with index.html
app.use('/api', (req, res) => {
  res.status(404).json({ error: `API route not found: ${req.method} ${req.originalUrl}` });
});

// Fallback Route for Single Page Application
app.get('*', (req, res) => {
  res.sendFile(path.join(__dirname, 'public', 'index.html'));
});

// Error handling middleware
// The full error (with SQL details) goes to the SERVER LOG only. The browser only ever gets a short,
// generic message, so no table names, SQL text or stack traces leak to the visitor.
app.use((err, req, res, next) => {
  console.error(err.stack || err);
  if (res.headersSent) return next(err);

  let status = 500;
  let message = 'Something went wrong. Please try again.';

  if (err.sqlState === '45000') {            // our own SIGNAL messages from triggers / procedures (written by us, safe to show)
    status = 400;
    message = err.sqlMessage || message;
  } else if (err.errno === 1062) {           // duplicate value in a UNIQUE column
    status = 409;
    message = 'That record already exists.';
  } else if (err.errno === 3819) {           // CHECK constraint failed
    status = 400;
    message = 'A value did not pass the database validation rules.';
  } else if (err.errno === 1452) {           // foreign key: referenced row does not exist
    status = 400;
    message = 'A referenced record does not exist.';
  } else if (err.errno === 1451) {           // foreign key: row is still used by another table
    status = 409;
    message = 'This record is still in use and cannot be removed.';
  } else if (err.errno === 1048) {           // NOT NULL column received nothing
    status = 400;
    message = 'A required value is missing.';
  } else if (err.errno === 1406) {           // text longer than the column allows
    status = 400;
    message = 'A value is too long.';
  } else if (err.type === 'entity.parse.failed') {
    status = 400;
    message = 'Invalid JSON in the request.';
  } else if (err.type === 'entity.too.large') {
    status = 413;
    message = 'The request is too large.';
  } else if (err.expose && err.status >= 400 && err.status < 500) {
    status = err.status;                     // other client mistakes (e.g. unsupported content type)
    message = err.message;
  }

  res.status(status).json({ error: message, message });
});

app.listen(PORT, '0.0.0.0', () => {
  console.log(`Server running at http://localhost:${PORT}`);
});