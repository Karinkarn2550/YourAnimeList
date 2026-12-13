// Shared SQL for anime "cards" (home list, bookmarks, studio page).
// It reads the database VIEWS instead of repeating the joins everywhere:
//   ActiveAnimeCatalog  = anime + studio, soft-deleted anime already removed
//   ActiveAnimeGenres   = anime <-> genre, soft-deleted anime already removed
//   AnimeRatingSummary  = average rating + number of reviews per anime
// Use:  `SELECT ${CARD_COLUMNS} ${CARD_FROM} WHERE ... ORDER BY ...`
const CARD_COLUMNS = `
  a.anime_id, a.title, a.release_type, a.release_year, a.synopsis, a.poster_url,
  a.studio_id, a.studio_name,
  COALESCE(rs.avg_rating, 0)   AS avg_rating,
  COALESCE(rs.review_count, 0) AS review_count,
  (SELECT GROUP_CONCAT(DISTINCT g.genre_name ORDER BY g.genre_name SEPARATOR ', ')
     FROM ActiveAnimeGenres g WHERE g.anime_id = a.anime_id) AS genres,
  (SELECT GROUP_CONCAT(DISTINCT g.genre_id ORDER BY g.genre_id)
     FROM ActiveAnimeGenres g WHERE g.anime_id = a.anime_id) AS genre_ids
`;

const CARD_FROM = `
  FROM ActiveAnimeCatalog a
  LEFT JOIN AnimeRatingSummary rs ON rs.anime_id = a.anime_id
`;

module.exports = { CARD_COLUMNS, CARD_FROM };