const db = require('../db');

const toId = (value) => {
  const n = Number(value);
  return Number.isInteger(n) && n > 0 ? n : null;
};

// POST /api/reviews  { anime_id, rating_score, review_text }
// Creates the review, or updates it if this viewer already reviewed the anime.
// (The database triggers check: rating 1-10, active Viewer, anime not deleted.)
exports.addReview = async (req, res, next) => {
  try {
    const viewerId = req.user.account_id;          // the logged-in Viewer, never taken from the request body
    const animeId = toId(req.body.anime_id);
    const rating = Number(req.body.rating_score);
    const text = String(req.body.review_text ?? '').trim();

    if (!animeId) {
      return res.status(400).json({ error: 'anime_id is required.' });
    }
    if (!Number.isInteger(rating) || rating < 1 || rating > 10) {
      return res.status(400).json({ error: 'Rating must be a whole number from 1 to 10.' });
    }
    if (text.length > 2000) {
      return res.status(400).json({ error: 'Review text is limited to 2000 characters.' });
    }

    const [result] = await db.query(`
      INSERT INTO Review (viewer_id, anime_id, rating_score, review_text)
      VALUES (?, ?, ?, ?)
      ON DUPLICATE KEY UPDATE rating_score = VALUES(rating_score), review_text = VALUES(review_text)
    `, [viewerId, animeId, rating, text || null]);

    const created = result.affectedRows === 1;   // 1 = new row, 2 = existing row changed
    res.json({
      success: true,
      created,
      message: created ? 'Review posted' : 'Review updated'
    });
  } catch (err) {
    next(err);
  }
};

// DELETE /api/reviews  { anime_id }
exports.deleteReview = async (req, res, next) => {
  try {
    const viewerId = req.user.account_id;
    const animeId = toId(req.body.anime_id);
    if (!animeId) {
      return res.status(400).json({ error: 'anime_id is required.' });
    }

    const [result] = await db.query(
      `DELETE FROM Review WHERE viewer_id = ? AND anime_id = ?`,
      [viewerId, animeId]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ error: 'Review not found.' });
    }
    res.json({ success: true, message: 'Review deleted' });
  } catch (err) {
    next(err);
  }
};