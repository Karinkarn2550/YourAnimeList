const db = require('../db');

// Fixed list (never taken from the request).
const TABLES = [
  'Account', 'Viewer', 'Admin', 'Developer', 'Genre', 'Studio', 'Anime', 'Staff',
  'Character', 'Voice_Actor', 'Hire', 'Voice', 'Anime_Genre', 'Bookmark', 'Review',
  'UserSession', 'LoginAttempt'
];

// GET /api/system/overview  - read-only look at the database itself (Developer page)
exports.getOverview = async (req, res, next) => {
  try {
    // One COUNT(*) per table. ?? is the identifier placeholder (the table name is escaped by the driver),
    // ? is the value placeholder - no SQL text is glued together with + or ${...}.
    const tables = await Promise.all(TABLES.map(async (t) => {
      const [rows] = await db.query('SELECT ? AS table_name, COUNT(*) AS row_count FROM ??', [t, t]);
      return rows[0];
    }));

    const [triggers] = await db.query(`
      SELECT TRIGGER_NAME AS name, ACTION_TIMING AS timing, EVENT_MANIPULATION AS event,
             EVENT_OBJECT_TABLE AS table_name
      FROM information_schema.TRIGGERS
      WHERE TRIGGER_SCHEMA = DATABASE()
      ORDER BY EVENT_OBJECT_TABLE, ACTION_TIMING, EVENT_MANIPULATION, TRIGGER_NAME
    `);

    const [procedures] = await db.query(`
      SELECT ROUTINE_NAME AS name
      FROM information_schema.ROUTINES
      WHERE ROUTINE_SCHEMA = DATABASE() AND ROUTINE_TYPE = 'PROCEDURE'
      ORDER BY ROUTINE_NAME
    `);

    const [views] = await db.query(`
      SELECT TABLE_NAME AS name
      FROM information_schema.VIEWS
      WHERE TABLE_SCHEMA = DATABASE()
      ORDER BY TABLE_NAME
    `);

    const [info] = await db.query('SELECT DATABASE() AS db_name, VERSION() AS version');

    res.json({
      success: true,
      data: { database: info[0], tables, triggers, procedures, views }
    });
  } catch (err) {
    next(err);
  }
};