const db = require('../db');
const { CARD_COLUMNS } = require('../lib/animeSql');

const WATCH_STATUSES = ['Plan to watch', 'Watching', 'Completed'];
const toId = (value) => {
  const n = Number(value);
  return Number.isInteger(n) && n > 0 ? n : null;
};

// The viewer is ALWAYS the logged-in account (req.user), never a number sent by the browser.

exports.getViewerBookmarks = async (req, res, next) => {
  try {
    const [rows] = await db.query(`
      SELECT ${CARD_COLUMNS},
             b.watch_status,
             DATE_FORMAT(b.date_added, '%Y-%m-%d') AS date_added
      FROM Bookmark b
      JOIN ActiveAnimeCatalog a ON a.anime_id = b.anime_id
      LEFT JOIN AnimeRatingSummary rs ON rs.anime_id = a.anime_id
      WHERE b.viewer_id = ?
      ORDER BY b.date_added DESC, a.title
    `, [req.user.account_id]);

    res.json({ success: true, data: rows });
  } catch (err) {
    next(err);
  }
};

exports.toggleBookmark = async (req, res, next) => {
  try {
    const animeId = toId(req.body.anime_id);
    if (!animeId) {
      return res.status(400).json({ error: 'anime_id is required.' });
    }
    const [result] = await db.query(`CALL ToggleBookmark(?, ?)`, [req.user.account_id, animeId]);
    res.json({ success: true, action: result[0][0].action });
  } catch (err) {
    next(err);
  }
};

// PUT /api/bookmarks/status  { anime_id, watch_status }
exports.updateWatchStatus = async (req, res, next) => {
  try {
    const animeId = toId(req.body.anime_id);
    const { watch_status } = req.body;
    if (!animeId) {
      return res.status(400).json({ error: 'anime_id is required.' });
    }
    if (!WATCH_STATUSES.includes(watch_status)) {
      return res.status(400).json({ error: `watch_status must be one of: ${WATCH_STATUSES.join(', ')}` });
    }

    await db.query(`CALL UpdateWatchStatus(?, ?, ?)`, [req.user.account_id, animeId, watch_status]);
    res.json({ success: true, message: 'Watch status updated', watch_status });
  } catch (err) {
    next(err);
  }
};