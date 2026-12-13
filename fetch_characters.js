// fetch_characters.js
// Fills Character.image_url for every character whose picture is still NULL.
//
// It works one ANIME at a time: it downloads that anime's character list from a website and
// matches YOUR characters by name. It now knows FOUR websites (all free, no key needed):
//
//     1. AniList            (best quality, tried first)
//     2. Jikan              = MyAnimeList
//     3. Kitsu
//     4. Shikimori
//
// A website is only asked when characters are still missing. So most anime are finished after
// AniList, and the others only fill the gaps. What happens for one anime:
//
//   * a character is "OK"    when a website has a character with the SAME name words
//   * a character is "CHECK" when the names only partly match (e.g. "Light" vs "Light Yagami"):
//                            the next website gets a chance to find a better match
//   * still missing after all lists?  -> last resort: search AniList for that character's NAME,
//                            and accept it only if that character appears in this same anime
//
// Once one website has identified the anime, the others are asked by its MyAnimeList number
// instead of searching by title (more exact, fewer requests).
// A website that keeps failing (offline, blocked in your country) is skipped for the rest of the run.
//
// Put this file in the "Database System" folder (next to db.js), then run:
//   node fetch_characters.js                  -> DRY RUN: prints matches + writes characters_preview.sql
//   node fetch_characters.js --apply          -> also UPDATEs your MySQL database
//   node fetch_characters.js --all            -> include characters that already have a picture
//   node fetch_characters.js --only="One Piece"   -> only anime whose title contains this text (good for a first test)
//   node fetch_characters.js --sources=anilist,kitsu   -> use only these websites, in this order
//                                                        (names: anilist, jikan, kitsu, shikimori)
//   node fetch_characters.js --no-search      -> skip the last-resort search by character name
//
// Needs Node 18+ (built-in fetch) and internet access. Every website is asked at most about one
// request per second (AniList 1.2 s), so a full run takes roughly 5-15 minutes.

const fs = require('fs');
try { require('dns').setDefaultResultOrder('ipv4first'); } catch (e) { /* older Node */ }

// ---------------------------------------------------------------------------------------------
// Settings + command line
// ---------------------------------------------------------------------------------------------
const argv = process.argv.slice(2);
const APPLY = argv.includes('--apply');
const ALL = argv.includes('--all');
const NO_SEARCH = argv.includes('--no-search');
const ONLY = (argv.find((a) => a.startsWith('--only=')) || '').slice(7).toLowerCase();
const SOURCES_ARG = (argv.find((a) => a.startsWith('--sources=')) || '').slice(10).toLowerCase();

const MAX_ANILIST_PAGES = 8;   // 8 pages x 25 = 200 characters per anime is plenty
const MAX_KITSU_PAGES = 10;    // 10 pages x 20 = 200 characters
const TIMEOUT_MS = 20000;      // give up on one request after 20 seconds
const FAILS_BEFORE_SKIP = 3;   // a website that fails this many times in a row is skipped
const GAP_SCALE = Number(process.env.FETCH_GAP_SCALE ?? 1); // only used by automatic tests

// minimum pause between two requests to the SAME website (milliseconds)
const GAPS = { anilist: 1200, jikan: 1200, kitsu: 700, shikimori: 1000 };

const SHIKIMORI_HOSTS = ['https://shikimori.one', 'https://shikimori.me'];
const USER_AGENT = 'YourAnimeList-student-project (character pictures)';

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const why = (err) => {
  const c = err && err.cause;
  return c ? `${err.message}: ${c.code || ''} ${c.message || ''}`.trim() : err.message;
};
const norm = (s) =>
  String(s || '')
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/[^a-z0-9]+/g, ' ')
    .trim();
const tokens = (s) => norm(s).split(' ').filter(Boolean);
// Romanisation variants must count as the SAME word: Tanjirou = Tanjiro, Yuuta = Yuta, Sohma = Souma = Soma.
// (Websites spell long vowels differently: "ou"/"oo"/"uu" vs a single letter, and a silent "h" like in Sohma.)
// Both sides are simplified the same way before comparing, so real different names still stay different.
const loose = (t) =>
  t.replace(/ou/g, 'o').replace(/oo/g, 'o').replace(/uu/g, 'u').replace(/ii/g, 'i').replace(/([aeiou])h(?![aeiou])/g, '$1');
const looseTokens = (s) => tokens(s).map(loose);
const sqlStr = (s) => "'" + String(s).replace(/\\/g, '\\\\').replace(/'/g, "''") + "'";

// ---------------------------------------------------------------------------------------------
// Talking to the websites: one shared helper (pauses, retries, time-out)
// ---------------------------------------------------------------------------------------------
const lastCall = {};
async function throttle(source) {
  const gap = (GAPS[source] || 1000) * GAP_SCALE;
  const wait = (lastCall[source] || 0) + gap - Date.now();
  if (wait > 0) await sleep(wait);
  lastCall[source] = Date.now();
}

// Returns the parsed JSON. Throws an Error with .status for HTTP errors (404 included).
async function httpJson(source, label, url, init = {}) {
  let lastErr;
  for (let attempt = 0; attempt < 4; attempt++) {
    await throttle(source);
    let res;
    try {
      res = await fetch(url, { ...init, signal: AbortSignal.timeout(TIMEOUT_MS) });
    } catch (err) {                                   // no internet, DNS problem, time-out ...
      lastErr = err;
      await sleep(Math.min(1000 * (attempt + 1), 4000) * GAP_SCALE);
      continue;
    }
    if (res.status === 429) {                         // "slow down"
      const wait = Number(res.headers.get('retry-after'));
      await sleep(((Number.isFinite(wait) && res.headers.get('retry-after') !== null ? wait : 20) + 1) * 1000 * GAP_SCALE);
      lastErr = new Error(label + ' rate limit');
      continue;
    }
    if (res.status >= 500) {                          // the website itself is struggling
      lastErr = new Error(label + ' answered HTTP ' + res.status);
      lastErr.status = res.status;
      await sleep(2000 * (attempt + 1) * GAP_SCALE);
      continue;
    }
    if (!res.ok) {
      const err = new Error(label + ' answered HTTP ' + res.status);
      err.status = res.status;
      throw err;
    }
    return res.json();
  }
  throw lastErr || new Error(label + ' did not answer');
}

// ---------------------------------------------------------------------------------------------
// Name matching
// score 3 = same words (any order)        -> confident
// score 2 = one name contains the other   -> CHECK (e.g. "Rimuru" vs "Rimuru Tempest")
// score 0 = no match
// ---------------------------------------------------------------------------------------------
function nameScore(dbName, candidateNames) {
  const a = looseTokens(dbName);
  if (!a.length) return 0;
  let best = 0;
  for (const cn of candidateNames) {
    const b = looseTokens(cn);
    if (!b.length) continue;
    const setA = new Set(a);
    const setB = new Set(b);
    const aInB = a.every((t) => setB.has(t));
    const bInA = b.every((t) => setA.has(t));
    if (aInB && bInA) return 3;
    if (aInB || bInA) best = Math.max(best, 2);
  }
  return best;
}

// Picks the best candidate for one of our characters. `used` = candidates already given to another character.
function matchCharacter(dbName, candidates, used) {
  let best = null;
  for (const cand of candidates) {
    const score = nameScore(dbName, cand.names);
    if (!score) continue;
    const adj = score - (used.has(cand) ? 1 : 0); // prefer a picture nobody has taken yet
    if (!best || adj > best.adj) best = { cand, score, adj };
  }
  return best ? { cand: best.cand, confident: best.score === 3 && best.adj === 3 } : null;
}

// Chooses the best anime from a website's search results.
// exact = one of its titles is EXACTLY our title (then we trust its MyAnimeList number).
function pickBest(results, title, year) {
  const target = norm(title);
  const names = (e) => (e.names || []).map(norm);
  const exact = results.filter((e) => names(e).includes(target));
  const exactYear = exact.find((e) => e.year === year);
  if (exactYear) return { item: exactYear, exact: true };
  if (exact.length) return { item: exact[0], exact: true };
  const sameYear = results.find((e) => e.year === year);
  return { item: sameYear || results[0] || null, exact: false };
}

// Is this anime (found by its number) really OUR anime?
function sameAnime(names, theirYear, title, year) {
  if (names.map(norm).includes(norm(title))) return true;
  return !!year && theirYear === year && nameScore(title, names) >= 2;
}

// ---------------------------------------------------------------------------------------------
// Website 1: AniList
// ---------------------------------------------------------------------------------------------
async function anilist(query, variables) {
  const body = await httpJson('anilist', 'AniList', 'https://graphql.anilist.co', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
    body: JSON.stringify({ query, variables }),
  });
  if (body.errors) throw new Error('AniList: ' + body.errors[0].message);
  return body.data;
}

async function charactersFromAniList(anime, ctx, wantedCount) {
  const found = await anilist(
    `query ($s: String) { Page(perPage: 6) { media(search: $s, type: ANIME) {
       id idMal seasonYear synonyms title { romaji english native } } } }`,
    { s: anime.title }
  );
  const media = ((found.Page && found.Page.media) || []).map((m) => ({
    id: m.id,
    malId: m.idMal,
    year: m.seasonYear,
    names: [m.title.romaji, m.title.english, m.title.native, ...(m.synonyms || [])].filter(Boolean),
  }));
  const { item: chosen, exact } = pickBest(media, anime.title, anime.year);
  if (!chosen) return null;
  if (exact && chosen.malId) ctx.malId = ctx.malId || chosen.malId;   // lets the other websites skip the title search
  ctx.names.push(...chosen.names.slice(0, 3));

  const out = [];
  for (let page = 1; page <= MAX_ANILIST_PAGES; page++) {
    const d = await anilist(
      `query ($id: Int, $p: Int) { Media(id: $id) { characters(page: $p, perPage: 25, sort: [ROLE, FAVOURITES_DESC]) {
         pageInfo { hasNextPage } nodes { name { full native alternative } image { large } } } } }`,
      { id: chosen.id, p: page }
    );
    const block = d.Media.characters;
    for (const n of block.nodes) {
      if (!n.image || !n.image.large || /default\.jpg$/.test(n.image.large)) continue;
      out.push({ names: [n.name.full, ...(n.name.alternative || [])].filter(Boolean), img: n.image.large });
    }
    if (!block.pageInfo.hasNextPage) break;
    if (out.length >= wantedCount * 3 && page >= 2) break; // plenty to choose from
  }
  return { animeName: chosen.names[0], list: out };
}

// Last resort: search AniList for a character by NAME, but only accept a character that is
// listed in THIS anime (so a different "Light" from another series is never used).
async function searchCharacterAniList(charName, animeNames) {
  const d = await anilist(
    `query ($s: String) { Page(perPage: 10) { characters(search: $s) {
       name { full alternative } image { large }
       media(perPage: 10) { nodes { title { romaji english native } synonyms } } } } }`,
    { s: charName }
  );
  const hits = [];
  for (const ch of (d.Page && d.Page.characters) || []) {
    if (!ch.image || !ch.image.large || /default\.jpg$/.test(ch.image.large)) continue;
    const names = [ch.name.full, ...(ch.name.alternative || [])].filter(Boolean);
    const nameSc = nameScore(charName, names);
    if (!nameSc) continue;
    let animeSc = 0;
    for (const node of (ch.media && ch.media.nodes) || []) {
      const titles = [node.title.romaji, node.title.english, node.title.native, ...(node.synonyms || [])].filter(Boolean);
      for (const t of animeNames) animeSc = Math.max(animeSc, nameScore(t, titles));
    }
    if (!animeSc) continue;                       // not in this anime -> a different character
    hits.push({ cand: { names, img: ch.image.large }, confident: nameSc === 3 && animeSc === 3, rank: nameSc * 10 + animeSc });
  }
  hits.sort((a, b) => b.rank - a.rank);
  return hits[0] ? { cand: hits[0].cand, confident: hits[0].confident } : null;
}

// ---------------------------------------------------------------------------------------------
// Website 2: Jikan = MyAnimeList
// ---------------------------------------------------------------------------------------------
async function jikan(path) {
  try {
    const body = await httpJson('jikan', 'Jikan', 'https://api.jikan.moe/v4' + path);
    return body.data || [];
  } catch (err) {
    if (err.status === 404) return [];            // "no such anime"
    throw err;
  }
}

async function charactersFromJikan(anime, ctx) {
  let malId = ctx.malId;
  let animeName = anime.title;
  if (!malId) {
    const results = await jikan('/anime?limit=6&sfw=true&q=' + encodeURIComponent(anime.title));
    const media = results.map((e) => ({
      id: e.mal_id,
      year: (e.aired && e.aired.prop && e.aired.prop.from && e.aired.prop.from.year) || e.year || null,
      names: [e.title, e.title_english, e.title_japanese, ...(e.titles || []).map((t) => t.title)].filter(Boolean),
    }));
    const { item: chosen, exact } = pickBest(media, anime.title, anime.year);
    if (!chosen) return null;
    malId = chosen.id;
    animeName = chosen.names[0];
    if (exact) ctx.malId = malId;
    ctx.names.push(...chosen.names.slice(0, 3));
  }
  const chars = await jikan(`/anime/${malId}/characters`);
  const list = chars
    .map((c) => {
      const raw = c.character.name || ''; // Jikan writes "Luffy, Monkey D."
      const flipped = raw.includes(',') ? raw.split(',').reverse().map((x) => x.trim()).join(' ') : raw;
      const img = c.character.images && c.character.images.jpg && c.character.images.jpg.image_url;
      return { names: [flipped, raw], img };
    })
    .filter((c) => c.img && !/questionmark/.test(c.img));
  return { animeName, list };
}

// ---------------------------------------------------------------------------------------------
// Website 3: Kitsu  (JSON:API format)
// ---------------------------------------------------------------------------------------------
async function kitsu(path, params) {
  const qs = params ? '?' + new URLSearchParams(params).toString() : '';
  return httpJson('kitsu', 'Kitsu', 'https://kitsu.io/api/edge' + path + qs, {
    headers: { Accept: 'application/vnd.api+json' },
  });
}

const kitsuAnime = (e) => {
  const a = e.attributes || {};
  const t = a.titles || {};
  return {
    id: e.id,
    year: a.startDate ? Number(String(a.startDate).slice(0, 4)) : null,
    names: [a.canonicalTitle, t.en, t.en_jp, t.ja_jp, ...(a.abbreviatedTitles || [])].filter(Boolean),
  };
};

async function charactersFromKitsu(anime, ctx) {
  let chosen = null;

  // fastest and most exact: ask Kitsu for the anime that has this MyAnimeList number
  if (ctx.malId) {
    try {
      const m = await kitsu('/mappings', {
        'filter[externalSite]': 'myanimelist/anime',
        'filter[externalId]': String(ctx.malId),
        include: 'item',
      });
      const item = (m.included || []).find((x) => x.type === 'anime');
      if (item) chosen = kitsuAnime(item);
    } catch (err) {
      if (err.status !== 404 && err.status !== 400) throw err;
    }
  }
  if (!chosen) {
    const found = await kitsu('/anime', { 'filter[text]': anime.title, 'page[limit]': '6' });
    const media = (found.data || []).map(kitsuAnime);
    const pick = pickBest(media, anime.title, anime.year);
    chosen = pick.item;
  }
  if (!chosen) return null;

  const list = [];
  for (let page = 0; page < MAX_KITSU_PAGES; page++) {
    const body = await kitsu(`/anime/${chosen.id}/characters`, {
      include: 'character',
      'page[limit]': '20',
      'page[offset]': String(page * 20),
    });
    for (const ch of (body.included || []).filter((x) => x.type === 'characters')) {
      const a = ch.attributes || {};
      const img = a.image && a.image.original;
      if (!img) continue;
      const n = a.names || {};
      list.push({ names: [a.canonicalName, n.en, n.ja_jp, ...(a.otherNames || [])].filter(Boolean), img });
    }
    if (!(body.data && body.data.length) || !(body.links && body.links.next)) break;
  }
  return { animeName: chosen.names[0], list };
}

// ---------------------------------------------------------------------------------------------
// Website 4: Shikimori  (its anime numbers are the same as MyAnimeList's)
// ---------------------------------------------------------------------------------------------
let shikiHost = null;   // the address that answered last time
async function shiki(path) {
  const hosts = shikiHost ? [shikiHost, ...SHIKIMORI_HOSTS.filter((h) => h !== shikiHost)] : SHIKIMORI_HOSTS;
  let lastErr;
  for (const host of hosts) {
    try {
      const body = await httpJson('shikimori', 'Shikimori', host + path, { headers: { 'User-Agent': USER_AGENT, Accept: 'application/json' } });
      shikiHost = host;
      return body;
    } catch (err) {
      if (err.status && err.status < 500) throw err;      // a real answer (e.g. 404): do not try another address
      lastErr = err;                                      // could not reach this address: try the next one
    }
  }
  throw lastErr;
}

async function charactersFromShikimori(anime, ctx) {
  let chosen = null;

  if (ctx.malId) {                                         // verify that this number is really our anime
    try {
      const a = await shiki(`/api/animes/${ctx.malId}`);
      const names = [a.name, a.russian, ...(a.english || []), ...(a.japanese || []), ...(a.synonyms || [])].filter(Boolean);
      const year = a.aired_on ? Number(String(a.aired_on).slice(0, 4)) : null;
      if (sameAnime(names, year, anime.title, anime.year)) chosen = { id: ctx.malId, names };
    } catch (err) {
      if (err.status !== 404) throw err;
    }
  }
  if (!chosen) {
    const results = await shiki('/api/animes?limit=6&order=popularity&search=' + encodeURIComponent(anime.title));
    const media = (Array.isArray(results) ? results : []).map((e) => ({
      id: e.id,
      year: e.aired_on ? Number(String(e.aired_on).slice(0, 4)) : null,
      names: [e.name, e.russian].filter(Boolean),
    }));
    chosen = pickBest(media, anime.title, anime.year).item;
  }
  if (!chosen) return null;

  const roles = await shiki(`/api/animes/${chosen.id}/roles`);
  const list = [];
  for (const r of Array.isArray(roles) ? roles : []) {
    if (!r.character) continue;                            // this role is a person (voice actor), not a character
    const raw = r.character.image && (r.character.image.original || r.character.image.preview);
    if (!raw || /missing/.test(raw)) continue;
    list.push({
      names: [r.character.name].filter(Boolean),            // (Russian names would never match anyway)
      img: /^https?:/.test(raw) ? raw : shikiHost + raw,
    });
  }
  return { animeName: chosen.names[0], list };
}

// ---------------------------------------------------------------------------------------------
// The list of websites + which ones are currently usable
// ---------------------------------------------------------------------------------------------
const SOURCES = {
  anilist:   { label: 'AniList',   get: charactersFromAniList },
  jikan:     { label: 'Jikan',     get: charactersFromJikan },
  kitsu:     { label: 'Kitsu',     get: charactersFromKitsu },
  shikimori: { label: 'Shikimori', get: charactersFromShikimori },
};
const health = {};
for (const key of Object.keys(SOURCES)) health[key] = { fails: 0, disabled: false };

function noteFailure(key, err, log) {
  const h = health[key];
  h.fails++;
  if (h.fails >= FAILS_BEFORE_SKIP && !h.disabled) {
    h.disabled = true;
    log(`   !!  ${SOURCES[key].label} keeps failing (${why(err)}) - skipping it for the rest of this run`);
  }
}

function chooseSources(arg) {
  if (!arg) return Object.keys(SOURCES);
  const picked = arg.split(',').map((s) => s.trim()).filter(Boolean);
  const unknown = picked.filter((s) => !SOURCES[s]);
  if (unknown.length) throw new Error(`Unknown website in --sources: ${unknown.join(', ')} (use: ${Object.keys(SOURCES).join(', ')})`);
  return picked;
}

// ---------------------------------------------------------------------------------------------
// Finds a picture for every character of ONE anime.
// Returns { best: Map(character_id -> {cand, confident, source}), notes: [text] }
// ---------------------------------------------------------------------------------------------
async function resolveCharacters(anime, sourceKeys, options = {}) {
  const log = options.log || (() => {});
  const ctx = { malId: null, names: [anime.title] };     // what we learn about this anime on the way
  const best = new Map();
  const notes = [];

  for (const key of sourceKeys) {
    const need = anime.chars.filter((c) => !(best.get(c.character_id) || {}).confident);
    if (!need.length) break;                             // everything has a confident match: no more websites needed
    if (health[key].disabled) continue;

    let result;
    try {
      result = await SOURCES[key].get(anime, ctx, anime.chars.length);
      health[key].fails = 0;
    } catch (err) {
      notes.push(`${SOURCES[key].label}: ${why(err)}`);
      noteFailure(key, err, log);
      continue;
    }
    if (!result || !result.list.length) {
      notes.push(`${SOURCES[key].label}: ${result ? 'no pictures' : 'anime not found'}`);
      continue;
    }

    const used = new Set();
    for (const c of need) {
      const m = matchCharacter(c.name, result.list, used);
      if (!m) continue;
      used.add(m.cand);
      const prev = best.get(c.character_id);
      if (!prev || (m.confident && !prev.confident)) {   // keep the old CHECK only if this one is no better
        best.set(c.character_id, { cand: m.cand, confident: m.confident, source: SOURCES[key].label });
      }
    }
  }

  // last resort for characters no list contained: search AniList by name (verified against the anime)
  if (!options.noSearch && !health.anilist.disabled) {
    for (const c of anime.chars.filter((x) => !best.has(x.character_id))) {
      try {
        const m = await searchCharacterAniList(c.name, ctx.names);
        health.anilist.fails = 0;
        if (m) best.set(c.character_id, { cand: m.cand, confident: m.confident, source: 'AniList search' });
      } catch (err) {
        noteFailure('anilist', err, log);
        if (health.anilist.disabled) break;
      }
    }
  }
  return { best, notes };
}

// ---------------------------------------------------------------------------------------------
async function main() {
  if (typeof fetch !== 'function') {
    console.error('This script needs Node 18 or newer (for the built-in fetch).');
    process.exit(1);
  }
  let sourceKeys;
  try {
    sourceKeys = chooseSources(SOURCES_ARG);
  } catch (err) {
    console.error(err.message);
    process.exit(1);
  }
  const db = require('./db');

  const [rows] = await db.query(
    'SELECT c.character_id, c.name, a.anime_id, a.title, a.release_year ' +
      'FROM `Character` c JOIN Anime a ON a.anime_id = c.anime_id ' +
      (ALL ? '' : 'WHERE c.image_url IS NULL ') +
      'ORDER BY a.anime_id, c.character_id'
  );

  const byAnime = new Map();
  for (const r of rows) {
    if (ONLY && !r.title.toLowerCase().includes(ONLY)) continue;
    if (!byAnime.has(r.anime_id)) byAnime.set(r.anime_id, { title: r.title, year: r.release_year, chars: [] });
    byAnime.get(r.anime_id).chars.push(r);
  }
  const total = [...byAnime.values()].reduce((n, a) => n + a.chars.length, 0);
  console.log(`${total} characters in ${byAnime.size} anime to look up${APPLY ? ' (APPLY mode)' : ' (dry run)'}`);
  console.log(`Websites, in this order: ${sourceKeys.map((k) => SOURCES[k].label).join(' > ')}${NO_SEARCH ? '' : '  (+ name search on AniList as a last resort)'}\n`);

  const sqlLines = [];
  const toCheck = [];
  const perSource = {};
  let found = 0;
  let n = 0;

  for (const [, anime] of byAnime) {
    n++;
    console.log(`[${n}/${byAnime.size}] ${anime.title}`);
    const { best, notes } = await resolveCharacters(anime, sourceKeys, { noSearch: NO_SEARCH, log: console.log });

    for (const c of anime.chars) {
      const m = best.get(c.character_id);
      if (!m) {
        console.log(`   --  ${c.name}  (not found anywhere)`);
        toCheck.push(`${anime.title}: ${c.name}  [not found]`);
        continue;
      }
      found++;
      perSource[m.source] = (perSource[m.source] || 0) + 1;
      const flag = m.confident ? '  OK  ' : ' CHECK';
      console.log(`  ${flag} ${c.name}  ->  ${m.cand.names[0]}   [${m.source}]`);
      if (!m.confident) toCheck.push(`${anime.title}: ${c.name}  ->  matched "${m.cand.names[0]}" (${m.source})`);
      sqlLines.push(
        `UPDATE \`Character\` SET image_url = ${sqlStr(m.cand.img)} WHERE character_id = ${c.character_id};` +
          `  -- ${m.source}` + (m.confident ? '' : `  CHECK: ${anime.title}: matched "${m.cand.names[0]}"`)
      );
      if (APPLY) await db.query('UPDATE `Character` SET image_url = ? WHERE character_id = ?', [m.cand.img, c.character_id]);
    }
    const missing = anime.chars.filter((c) => !best.has(c.character_id)).length;
    if (missing && notes.length) console.log(`   (${notes.join(' | ')})`);
  }

  fs.writeFileSync('characters_preview.sql', sqlLines.join('\n') + '\n', 'utf8');
  console.log(`\nFound a picture for ${found} of ${total} characters.`);
  console.log('Where the pictures came from: ' + (Object.keys(perSource).length
    ? Object.entries(perSource).map(([k, v]) => `${k} ${v}`).join(', ') : 'nowhere'));
  console.log('Wrote characters_preview.sql (you can also run it in MySQL Workbench).');
  const off = Object.keys(health).filter((k) => health[k].disabled);
  if (off.length) console.log(`Skipped during the run because they kept failing: ${off.map((k) => SOURCES[k].label).join(', ')}`);
  if (toCheck.length) {
    console.log('\nPlease double-check these (wrong match or nothing found):');
    toCheck.forEach((t) => console.log('  - ' + t));
  }
  if (!APPLY) console.log('\nDry run only - nothing was changed. Run again with --apply to save the pictures.');
  await db.end();
}

if (require.main === module) {
  main().catch((err) => {
    console.error(err);
    process.exit(1);
  });
}

module.exports = { nameScore, matchCharacter, pickBest, sameAnime, resolveCharacters, searchCharacterAniList, chooseSources, SOURCES, health };