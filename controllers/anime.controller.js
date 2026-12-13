const db = require('../db');
const { CARD_COLUMNS, CARD_FROM } = require('../lib/animeSql');

exports.getActiveAnime = async (req, res, next) => {
  try {
    const { search, genre_id, release_type, studio_id } = req.query;
    const where = [];
    const params = [];

    if (search) {
      where.push('(a.title LIKE ? OR a.synopsis LIKE ?)');
      params.push(`%${search}%`, `%${search}%`);
    }
    if (release_type) {
      where.push('a.release_type = ?');
      params.push(release_type);
    }
    if (studio_id) {
      where.push('a.studio_id = ?');
      params.push(studio_id);
    }
    if (genre_id) {
      where.push('EXISTS (SELECT 1 FROM ActiveAnimeGenres gf WHERE gf.anime_id = a.anime_id AND gf.genre_id = ?)');
      params.push(genre_id);
    }

    const query = `
      SELECT ${CARD_COLUMNS}
      ${CARD_FROM}
      ${where.length ? 'WHERE ' + where.join(' AND ') : ''}
      ORDER BY a.anime_id DESC
    `;

    const [rows] = await db.query(query, params);
    res.json({ success: true, data: rows });
  } catch (err) {
    next(err);
  }
};

exports.getAllAnimeAdmin = async (req, res, next) => {
  try {
    const query = `
      SELECT a.anime_id, a.title, a.release_type, a.release_year, a.is_deleted, a.poster_url,
             s.name AS studio_name,
             GROUP_CONCAT(DISTINCT g.genre_name SEPARATOR ', ') AS genres
      FROM Anime a
      JOIN Studio s ON s.studio_id = a.studio_id
      LEFT JOIN Anime_Genre ag ON ag.anime_id = a.anime_id
      LEFT JOIN Genre g ON g.genre_id = ag.genre_id
      GROUP BY a.anime_id, s.name
      ORDER BY a.anime_id DESC
    `;
    const [rows] = await db.query(query);
    res.json({ success: true, data: rows });
  } catch (err) {
    next(err);
  }
};

exports.getAnimeById = async (req, res, next) => {
  try {
    const id = toId(req.params.id);
    if (!id) return res.status(400).json({ success: false, message: 'Invalid anime id.' });
    const [animeRows] = await db.query(`
      SELECT a.*, s.name AS studio_name, s.founded_year AS studio_founded_year,
             (SELECT GROUP_CONCAT(DISTINCT g.genre_name SEPARATOR ', ')
                FROM Anime_Genre ag JOIN Genre g ON g.genre_id = ag.genre_id
               WHERE ag.anime_id = a.anime_id) AS genres,
             (SELECT GROUP_CONCAT(DISTINCT g.genre_id)
                FROM Anime_Genre ag JOIN Genre g ON g.genre_id = ag.genre_id
               WHERE ag.anime_id = a.anime_id) AS genre_ids,
             COALESCE(rs.avg_rating, 0)   AS avg_rating,
             COALESCE(rs.review_count, 0) AS review_count
      FROM Anime a
      JOIN Studio s ON s.studio_id = a.studio_id
      LEFT JOIN AnimeRatingSummary rs ON rs.anime_id = a.anime_id
      WHERE a.anime_id = ?
    `, [id]);

    if (!animeRows.length) {
      return res.status(404).json({ success: false, message: 'Anime not found' });
    }

    // A soft-deleted anime is only visible to staff
    const isStaff = req.user && (req.user.account_type === 'Admin' || req.user.account_type === 'Developer');
    if (animeRows[0].is_deleted && !isStaff) {
      return res.status(404).json({ success: false, message: 'Anime not found' });
    }

    const [characters] = await db.query(`
      SELECT c.character_id, c.name AS character_name, c.role_type, c.image_url AS character_image_url,
             va.voice_actor_id, va.name AS voice_actor_name, va.language, va.image_url AS voice_actor_image_url,
             v.role_priority
      FROM \`Character\` c
      LEFT JOIN Voice v ON v.character_id = c.character_id
      LEFT JOIN Voice_Actor va ON va.voice_actor_id = v.voice_actor_id
      WHERE c.anime_id = ?
      ORDER BY FIELD(c.role_type, 'Protagonist', 'Main', 'Antagonist', 'Supporting'), c.character_id, v.role_priority
    `, [id]);

    const [reviews] = await db.query(`
      SELECT r.viewer_id, r.rating_score, r.review_text,
             DATE_FORMAT(r.created_at, '%Y-%m-%d') AS created_at,
             DATE_FORMAT(r.updated_at, '%Y-%m-%d') AS updated_at,
             ac.username
      FROM Review r
      JOIN Account ac ON ac.account_id = r.viewer_id
      WHERE r.anime_id = ?
      ORDER BY r.created_at DESC
    `, [id]);

    // People who work at this anime's studio (shown on the detail page)
    const [staff] = await db.query(`
      SELECT staff_id, name, role
      FROM Staff
      WHERE studio_id = ?
      ORDER BY role, name
    `, [animeRows[0].studio_id]);

    res.json({
      success: true,
      data: {
        ...animeRows[0],
        characters,
        reviews,
        staff
      }
    });
  } catch (err) {
    next(err);
  }
};

// ---------- helpers shared by createAnime and updateAnime ----------

const PRIORITIES = ['Main', 'Supporting', 'Guest'];
// Same list as the CHECK constraint chk_anime_release_type in the database
const RELEASE_TYPES = ['TV', 'Movie', 'OVA', 'ONA', 'Special'];
const clean = (value) => String(value ?? '').trim();
const toId = (value) => {
  const n = Number(value);
  return Number.isInteger(n) && n > 0 ? n : null;
};

// Checks what the Admin / Developer typed BEFORE it reaches the database (used by createAnime AND updateAnime).
// Returns an error message, or null when everything is fine. The database still has its own CHECK
// constraints and triggers as a second line of defence.
function validateAnimeInput(body) {
  const { title, release_type, release_year, synopsis, poster_url, studio_id, genre_ids } = body;

  const name = clean(title);
  if (!name) return 'Title is required.';
  if (name.length > 150) return 'Title must be 150 characters or fewer.';

  if (!RELEASE_TYPES.includes(release_type)) {
    return `Release type must be one of: ${RELEASE_TYPES.join(', ')}.`;
  }

  const year = Number(release_year);
  if (release_year === '' || release_year === null || release_year === undefined ||
      !Number.isInteger(year) || year < 1900 || year > 2100) {
    return 'Release year must be a whole number from 1900 to 2100.';
  }

  if (!toId(studio_id)) return 'Please choose a studio.';

  if (poster_url) {
    const url = clean(poster_url);
    if (url.length > 500) return 'Poster URL must be 500 characters or fewer.';
    if (!/^https?:\/\//i.test(url)) return 'Poster URL must start with http:// or https://';
  }

  if (synopsis && String(synopsis).length > 10000) return 'Synopsis must be 10,000 characters or fewer.';

  if (genre_ids !== undefined && genre_ids !== null) {
    if (!Array.isArray(genre_ids) || !genre_ids.every((g) => toId(g))) {
      return 'Genres must be a list of valid genre ids.';
    }
  }
  return null;
}

// Characters + voice actors typed into the form -> JSON understood by AddCastToAnime.
// Rows without a character name are dropped. Returns null when there is nothing to add.
function buildCastJson(characters) {
  const castList = (Array.isArray(characters) ? characters : [])
    .map(c => ({
      name: clean(c.name),
      role_type: clean(c.role_type) || 'Supporting',
      image_url: clean(c.image_url) || null,
      voice_actor: clean(c.voice_actor),
      language: clean(c.language) || 'Japanese',
      voice_actor_image_url: clean(c.voice_actor_image_url) || null,
      role_priority: PRIORITIES.includes(c.role_priority) ? c.role_priority : 'Supporting'
    }))
    .filter(c => c.name.length > 0);
  return castList.length > 0 ? JSON.stringify(castList) : null;
}

// Pictures of characters / voice actors that already exist -> JSON for UpdateAnime
function buildImageUpdatesJson(characterImages, voiceActorImages) {
  const characters = (Array.isArray(characterImages) ? characterImages : [])
    .filter(x => Number.isInteger(Number(x.character_id)) && Number(x.character_id) > 0)
    .map(x => ({ character_id: Number(x.character_id), image_url: clean(x.image_url) }));
  const voice_actors = (Array.isArray(voiceActorImages) ? voiceActorImages : [])
    .filter(x => Number.isInteger(Number(x.voice_actor_id)) && Number(x.voice_actor_id) > 0)
    .map(x => ({ voice_actor_id: Number(x.voice_actor_id), image_url: clean(x.image_url) }));
  return characters.length || voice_actors.length ? JSON.stringify({ characters, voice_actors }) : null;
}

// Turn a MySQL error into a friendly HTTP response
function sendDbError(res, error, fallbackMessage) {
  if (error.errno === 1062) {
    return res.status(409).json({ error: 'An anime with that title already exists.' });
  }
  if (error.errno === 1452) {                  // a studio or genre id that does not exist
    return res.status(400).json({ error: 'The selected studio or genre does not exist.' });
  }
  if (error.sqlState === '45000') {            // our own SIGNAL messages (written by us, safe to show)
    return res.status(400).json({ error: error.sqlMessage || fallbackMessage });
  }
  // Anything else: the details stay in the server log (console.error in the caller), the browser gets a fixed sentence.
  return res.status(500).json({ error: fallbackMessage });
}

exports.createAnime = async (req, res) => {
  try {
    const { title, release_type, release_year, synopsis, poster_url, studio_id, genre_ids, characters } = req.body;

    // Validate BEFORE calling the stored procedure (updateAnime does the same)
    const problem = validateAnimeInput(req.body);
    if (problem) return res.status(400).json({ error: problem });

    // Who added it? The logged-in Admin (a Developer has no Admin row, so NULL). Never trust the request body for this.
    const admin_id = req.user.account_type === 'Admin' ? req.user.account_id : null;

    const genreJson = (Array.isArray(genre_ids) && genre_ids.length > 0)
      ? JSON.stringify(genre_ids.map(Number))
      : null;

    const [rows] = await db.query(
      'CALL AddAnime(?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [
        clean(title),
        release_type,
        Number(release_year),
        synopsis || null,
        clean(poster_url) || null,
        Number(studio_id),
        admin_id || null,
        genreJson,
        buildCastJson(characters)
      ]
    );

    res.status(201).json({
      message: 'Anime added successfully',
      anime_id: rows[0]?.[0]?.anime_id
    });
  } catch (error) {
    console.error('Error adding anime:', error);
    sendDbError(res, error, 'Failed to create anime record');
  }
};

// PUT /api/anime/:id  - Admin edit from the anime detail page
exports.updateAnime = async (req, res) => {
  try {
    const animeId = Number(req.params.id);
    if (!Number.isInteger(animeId) || animeId < 1) {
      return res.status(400).json({ error: 'Invalid anime id.' });
    }

    const {
      title, release_type, release_year, synopsis, poster_url, studio_id,
      genre_ids, characters, character_images, voice_actor_images
    } = req.body;
    const admin_id = req.user.account_id;      // the logged-in Admin (the route already requires the Admin role)
    const problem = validateAnimeInput(req.body);
    if (problem) return res.status(400).json({ error: problem });

    // undefined -> leave genres alone, [] -> remove all, [1,2] -> replace
    const genreJson = Array.isArray(genre_ids) ? JSON.stringify(genre_ids.map(Number)) : null;

    await db.query(
      'CALL UpdateAnime(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [
        animeId,
        admin_id,
        clean(title),
        release_type,
        Number(release_year),
        synopsis || null,
        clean(poster_url) || null,
        Number(studio_id),
        genreJson,
        buildCastJson(characters),
        buildImageUpdatesJson(character_images, voice_actor_images)
      ]
    );

    res.json({ success: true, message: 'Anime updated successfully', anime_id: animeId });
  } catch (error) {
    console.error('Error updating anime:', error);
    sendDbError(res, error, 'Failed to update anime record');
  }
};

exports.softDeleteAnime = async (req, res, next) => {
  try {
    const id = toId(req.params.id);
    if (!id) return res.status(400).json({ error: 'Invalid anime id.' });
    await db.query(`CALL SoftDeleteAnime(?)`, [id]);
    res.json({ success: true, message: 'Anime soft-deleted successfully' });
  } catch (err) {
    next(err);
  }
};

exports.restoreAnime = async (req, res, next) => {
  try {
    const id = toId(req.params.id);
    if (!id) return res.status(400).json({ error: 'Invalid anime id.' });
    await db.query(`CALL RestoreAnime(?)`, [id]);
    res.json({ success: true, message: 'Anime restored successfully' });
  } catch (err) {
    next(err);
  }
};

exports.searchAnime = async (req, res) => {
  try {
    const { category = 'All', q = '' } = req.query;

    // Dropdown value -> name understood by SearchAnimeByCategory
    const categoryMap = {
      'all': 'All',
      'title': 'Title',
      'genre': 'Genres', 'genres': 'Genres',
      'studio': 'Studios', 'studios': 'Studios',
      'voice actor': 'Voice Actors', 'voice_actor': 'Voice Actors', 'voice actors': 'Voice Actors',
      'character': 'Characters', 'characters': 'Characters'
    };
    const normalizedCategory = categoryMap[String(category).trim().toLowerCase()] || 'All';

    // The stored procedure parameter is VARCHAR(150)
    const term = String(q).trim().slice(0, 150);

    const [rows] = await db.query('CALL SearchAnimeByCategory(?, ?)', [normalizedCategory, term]);
    const results = Array.isArray(rows[0]) ? rows[0] : [];

    return res.status(200).json({
      success: true,
      category: normalizedCategory,
      query: term,
      count: results.length,
      data: results
    });
  } catch (error) {
    console.error('Error executing category search:', error);
    return res.status(500).json({
      success: false,
      message: 'Search failed. Please try again.',
      error: 'Search failed. Please try again.'
    });
  }
};