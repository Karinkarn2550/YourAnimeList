const db = require('../db');

// GET /api/genres  - plain list used by the dropdowns and checkboxes
exports.getAllGenres = async (req, res) => {
  try {
    const [genres] = await db.query('SELECT genre_id, genre_name FROM Genre ORDER BY genre_name ASC');
    res.json(genres);
  } catch (error) {
    console.error('Error loading genres:', error);          // details stay in the server log
    res.status(500).json({ error: 'Failed to load genres.' }); // the browser only gets a generic sentence
  }
};
