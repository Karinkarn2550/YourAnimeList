const mysql = require('mysql2/promise');
require('dotenv').config();

// Database login details come ONLY from the .env file (never written in the code).
// Copy .env.example to .env and fill in DB_USER and DB_PASSWORD.
// The server refuses to start without them, so a missing .env is noticed immediately.
const missing = ['DB_USER', 'DB_PASSWORD'].filter((name) => process.env[name] === undefined);
if (missing.length) {
  console.error(`Missing ${missing.join(' and ')} in the .env file. Copy .env.example to .env and fill it in.`);
  process.exit(1);
}

const pool = mysql.createPool({
  host: process.env.DB_HOST || 'localhost',
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  database: process.env.DB_NAME || 'animation_production',
  port: process.env.DB_PORT || 3306,
  waitForConnections: true,
  connectionLimit: 10,
  queueLimit: 0,
  // One statement per query. Together with the ? placeholders this stops "stacked" SQL injection
  // (e.g. "...; DROP TABLE Account"). CALL procedure(...) still works normally.
  multipleStatements: false
});

module.exports = pool;
