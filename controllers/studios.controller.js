const db = require('../db');
const { CARD_COLUMNS, CARD_FROM } = require('../lib/animeSql');

// GET /api/studios  - plain list used by dropdowns (unchanged)
exports.getAllStudios = async (req, res) => {
  try {
    const [studios] = await db.query('SELECT studio_id, name FROM Studio ORDER BY name ASC');
    res.json(studios);
  } catch (error) {
    console.error('Error loading studios:', error);          // details stay in the server log
    res.status(500).json({ error: 'Failed to load studios.' }); // the browser only gets a generic sentence
  }
};

// GET /api/studios/overview  - every studio with its counts (Studios page)
exports.getStudiosOverview = async (req, res, next) => {
  try {
    const [rows] = await db.query(`
      SELECT s.studio_id, s.name, s.founded_year,
             (SELECT COUNT(*) FROM ActiveAnimeCatalog c WHERE c.studio_id = s.studio_id) AS anime_count,
             (SELECT COUNT(*) FROM Staff st            WHERE st.studio_id = s.studio_id) AS staff_count,
             (SELECT COUNT(*) FROM Hire h
               WHERE h.studio_id = s.studio_id AND h.contract_expire_date >= CURDATE())  AS voice_actor_count
      FROM Studio s
      ORDER BY anime_count DESC, s.name
    `);
    res.json({ success: true, data: rows });
  } catch (err) {
    next(err);
  }
};

// GET /api/studios/:id  - one studio: its anime, staff and contracted voice actors.
// (Salary and staff e-mail addresses are deliberately NOT returned.)
exports.getStudioById = async (req, res, next) => {
  try {
    const id = Number(req.params.id);
    if (!Number.isInteger(id) || id < 1) {
      return res.status(400).json({ error: 'Invalid studio id.' });
    }

    const [studios] = await db.query(
      'SELECT studio_id, name, founded_year FROM Studio WHERE studio_id = ?', [id]
    );
    if (!studios.length) {
      return res.status(404).json({ success: false, error: 'Studio not found' });
    }

    const [anime] = await db.query(`
      SELECT ${CARD_COLUMNS}
      ${CARD_FROM}
      WHERE a.studio_id = ?
      ORDER BY a.release_year DESC, a.title
    `, [id]);

    const [staff] = await db.query(
      'SELECT staff_id, name, role FROM Staff WHERE studio_id = ? ORDER BY role, name', [id]
    );

    const [voiceActors] = await db.query(`
      SELECT va.voice_actor_id, va.name, va.language, va.image_url,
             DATE_FORMAT(h.hire_date, '%Y-%m-%d')            AS hire_date,
             DATE_FORMAT(h.contract_expire_date, '%Y-%m-%d') AS contract_expire_date,
             (h.contract_expire_date >= CURDATE())           AS is_active
      FROM Hire h
      JOIN Voice_Actor va ON va.voice_actor_id = h.voice_actor_id
      WHERE h.studio_id = ?
      ORDER BY is_active DESC, va.name
    `, [id]);

    res.json({
      success: true,
      data: { studio: studios[0], anime, staff, voice_actors: voiceActors }
    });
  } catch (err) {
    next(err);
  }
};