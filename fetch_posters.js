// fetch_posters.js
// Fills Anime.poster_url for every anime whose poster is still NULL,
// using the free Jikan API (an unofficial MyAnimeList API, no key needed).
//
// Put this file in the "Database System" folder (next to db.js), then run:
//   node fetch_posters.js            -> DRY RUN: prints matches + writes posters_preview.sql
//   node fetch_posters.js --apply    -> also UPDATEs your MySQL database
//   node fetch_posters.js --all      -> include anime that already have a poster
//
// Needs Node 18+ (built-in fetch) and internet access. It makes about one
// request per second, so 108 anime take roughly 2-3 minutes.

const fs = require('fs');
try { require('dns').setDefaultResultOrder('ipv4first'); } catch (e) { /* older Node */ }

const APPLY = process.argv.includes('--apply');
const ALL = process.argv.includes('--all');
const DELAY_MS = 1200;

const why = (err) => {
  const c = err && err.cause;
  return c ? `${err.message}: ${c.code || ''} ${c.message || ''}`.trim() : err.message;
};
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const norm = (s) =>
  String(s || '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, ' ')
    .trim();
const sqlStr = (s) => "'" + String(s).replace(/\\/g, '\\\\').replace(/'/g, "''") + "'";

// Chooses the best Jikan result for one of our anime.
// Returns { entry, confident } where confident = exact title match (+ same year when known).
function pickBest(results, title, year) {
  const target = norm(title);
  const names = (e) =>
    [e.title, e.title_english, e.title_japanese, ...(e.titles || []).map((t) => t.title)]
      .filter(Boolean)
      .map(norm);
  const yearOf = (e) => (e.aired && e.aired.prop && e.aired.prop.from ? e.aired.prop.from.year : e.year) || null;

  const exact = results.filter((e) => names(e).includes(target));
  const exactYear = exact.find((e) => yearOf(e) === year);
  if (exactYear) return { entry: exactYear, confident: true };
  if (exact.length) return { entry: exact[0], confident: true };

  const sameYear = results.find((e) => yearOf(e) === year);
  if (sameYear) return { entry: sameYear, confident: false };
  return { entry: results[0] || null, confident: false };
}

async function searchJikan(title) {
  const url = 'https://api.jikan.moe/v4/anime?limit=6&sfw=true&q=' + encodeURIComponent(title);
  for (let attempt = 0; attempt < 4; attempt++) {
    const res = await fetch(url);
    if (res.status === 429) {
      await sleep(2500);
      continue;
    }
    if (!res.ok) throw new Error('Jikan answered HTTP ' + res.status);
    const body = await res.json();
    return body.data || [];
  }
  throw new Error('Jikan rate limit - try again in a minute');
}

// Fallback source: AniList (also free, no key). Converted to the same shape as Jikan results.
async function searchAniList(title) {
  const query = `query ($s: String) { Page(perPage: 6) { media(search: $s, type: ANIME) {
    title { romaji english native } seasonYear coverImage { extraLarge large } } } }`;
  for (let attempt = 0; attempt < 3; attempt++) {
    const res = await fetch('https://graphql.anilist.co', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
      body: JSON.stringify({ query, variables: { s: title } }),
    });
    if (res.status === 429) {
      await sleep(5000);
      continue;
    }
    if (!res.ok) throw new Error('AniList answered HTTP ' + res.status);
    const body = await res.json();
    return ((body.data && body.data.Page && body.data.Page.media) || []).map((m) => ({
      title: m.title.romaji,
      title_english: m.title.english,
      title_japanese: m.title.native,
      titles: [],
      aired: { prop: { from: { year: m.seasonYear } } },
      images: { jpg: { large_image_url: m.coverImage.extraLarge || m.coverImage.large } },
    }));
  }
  throw new Error('AniList rate limit - try again in a minute');
}

// Third source: the normal MyAnimeList search page (best effort - it reads the web page).
async function searchMAL(title) {
  const res = await fetch('https://myanimelist.net/anime.php?cat=anime&q=' + encodeURIComponent(title), {
    headers: {
      'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36',
      Accept: 'text/html',
    },
  });
  if (!res.ok) throw new Error('MyAnimeList answered HTTP ' + res.status);
  const html = await res.text();
  const decode = (t) =>
    t.replace(/&amp;/g, '&').replace(/&#0?39;|&apos;/g, "'").replace(/&quot;/g, '"').replace(/&lt;/g, '<').replace(/&gt;/g, '>');
  const out = [];
  for (const row of html.split(/<tr>/i)) {
    const link = row.match(/href="https:\/\/myanimelist\.net\/anime\/(\d+)\/[^"]*"/);
    const name = row.match(/<strong>([^<]+)<\/strong>/);
    const img = row.match(/data-src="(https:\/\/cdn\.myanimelist\.net\/[^"]+)"/);
    if (!link || !name || !img) continue;
    // thumbnail -> full-size poster:  /r/50x70/images/anime/1/2.jpg?s=x  ->  /images/anime/1/2l.jpg
    const big = img[1].replace(/\/r\/\d+x\d+\//, '/').replace(/\?.*$/, '').replace(/\.(jpg|webp|png)$/i, 'l.$1');
    out.push({
      title: decode(name[1]),
      titles: [],
      aired: { prop: { from: { year: null } } },
      images: { jpg: { large_image_url: big } },
    });
    if (out.length >= 6) break;
  }
  return out;
}

const sources = [
  { name: 'Jikan', run: searchJikan, off: false },
  { name: 'AniList', run: searchAniList, off: false },
  { name: 'MyAnimeList', run: searchMAL, off: false },
];

// Tries each source in turn. A source that cannot be reached at all is skipped for the rest of the run.
async function search(title) {
  const problems = [];
  for (const src of sources) {
    if (src.off) {
      problems.push(`${src.name}: unreachable`);
      continue;
    }
    try {
      const results = await src.run(title);
      if (results.length) return results;
      problems.push(`${src.name}: no results`);
    } catch (err) {
      if (err.cause) src.off = true; // network-level failure (blocked / offline)
      problems.push(`${src.name}: ${why(err)}`);
    }
  }
  throw new Error(problems.join(' | '));
}

async function main() {
  if (typeof fetch !== 'function') {
    console.error('This script needs Node 18 or newer (for the built-in fetch).');
    process.exit(1);
  }
  const db = require('./db');

  const [rows] = await db.query(
    'SELECT anime_id, title, release_year FROM Anime ' +
      (ALL ? '' : 'WHERE poster_url IS NULL ') +
      'ORDER BY anime_id'
  );
  console.log(`${rows.length} anime to look up${APPLY ? ' (APPLY mode)' : ' (dry run)'}\n`);

  const sqlLines = [];
  const toCheck = [];
  let found = 0;

  for (const row of rows) {
    let line;
    try {
      const results = await search(row.title);
      const { entry, confident } = pickBest(results, row.title, row.release_year);
      const img =
        entry && entry.images && entry.images.jpg
          ? entry.images.jpg.large_image_url || entry.images.jpg.image_url
          : null;

      if (!img) {
        line = `  --  ${row.title}  (no result)`;
        toCheck.push(row.title + '  [no result]');
      } else {
        found++;
        const flag = confident ? '  OK  ' : ' CHECK';
        line = `${flag}  ${row.title}  ->  ${entry.title} (${img})`;
        if (!confident) toCheck.push(`${row.title}  ->  matched "${entry.title}"`);
        sqlLines.push(
          `UPDATE Anime SET poster_url = ${sqlStr(img)} WHERE anime_id = ${row.anime_id};` +
            (confident ? '' : `  -- CHECK: matched "${entry.title}"`)
        );
        if (APPLY) {
          await db.query('UPDATE Anime SET poster_url = ? WHERE anime_id = ?', [img, row.anime_id]);
        }
      }
    } catch (err) {
      line = `  !!  ${row.title}  (${err.message})`;
      toCheck.push(row.title + '  [error: ' + err.message + ']');
    }
    console.log(line);
    await sleep(DELAY_MS);
  }

  fs.writeFileSync('posters_preview.sql', sqlLines.join('\n') + '\n', 'utf8');
  console.log(`\nFound a poster for ${found} of ${rows.length}.`);
  console.log('Wrote posters_preview.sql (you can also run it in MySQL Workbench).');
  if (toCheck.length) {
    console.log('\nPlease double-check these (wrong match or nothing found):');
    toCheck.forEach((t) => console.log('  - ' + t));
  }
  if (!APPLY) console.log('\nDry run only - nothing was changed. Run again with --apply to save the posters.');
  await db.end();
}

if (require.main === module) {
  main().catch((err) => {
    console.error(err);
    process.exit(1);
  });
}

module.exports = { pickBest };