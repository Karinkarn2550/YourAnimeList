// fetch_voice_actors.js
// Fills Voice_Actor.image_url for every voice actor whose picture is still NULL.
// Looks each person up by name on AniList (free, no key). If AniList has no good match,
// it tries Jikan (MyAnimeList) instead.
//
// Put this file in the "Database System" folder (next to db.js and fetch_posters.js), then run:
//   node fetch_voice_actors.js                   -> DRY RUN: prints matches + writes voice_actors_preview.sql
//   node fetch_voice_actors.js --apply           -> also UPDATEs your MySQL database
//   node fetch_voice_actors.js --all             -> include voice actors that already have a picture
//   node fetch_voice_actors.js --only="Saori"    -> only names containing this text (good for a first test)
//
// Needs Node 18+ (built-in fetch) and internet access. One request per person,
// about one per 1.2 seconds, so ~250 voice actors take around 5-6 minutes.

const fs = require('fs');
try { require('dns').setDefaultResultOrder('ipv4first'); } catch (e) { /* older Node */ }

const APPLY = process.argv.includes('--apply');
const ALL = process.argv.includes('--all');
const ONLY = (process.argv.find((a) => a.startsWith('--only=')) || '').slice(7).toLowerCase();
const DELAY_MS = 1200;

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const why = (err) => {
  const c = err && err.cause;
  return c ? `${err.message}: ${c.code || ''} ${c.message || ''}`.trim() : err.message;
};
const sqlStr = (s) => "'" + String(s).replace(/\\/g, '\\\\').replace(/'/g, "''") + "'";

// Strict words: lower-case, accents/macrons removed ("Yūichirō" -> "yuichiro").
const norm = (s) =>
  String(s || '')
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/[^a-z0-9]+/g, ' ')
    .trim();
const tokens = (s) => norm(s).split(' ').filter(Boolean);
// Loose words: also treat romanisation variants as equal (Oonishi = Onishi, Yuuki = Yuki, Kenjirou = Kenjiro).
const loose = (t) => t.replace(/ou/g, 'o').replace(/oo/g, 'o').replace(/uu/g, 'u').replace(/ii/g, 'i').replace(/h(?=[^aeiou]|$)/g, '');
const looseTokens = (s) => tokens(s).map(loose);

// ---------------------------------------------------------------------------------------------
// Name matching
// 3 = same words in any order (also with romanisation variants)  -> confident
// 2 = one name contains the other                                -> CHECK
// 0 = no match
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
    // Only count "contains" when the shorter name has 2+ words, so "Rin" never matches "Rin Kusumi".
    if ((aInB && a.length >= 2) || (bInA && b.length >= 2)) best = Math.max(best, 2);
  }
  return best;
}

// Chooses the best person from a list of candidates {names, img, lang}.
function pickPerson(dbName, dbLanguage, candidates) {
  let best = null;
  for (const cand of candidates) {
    const score = nameScore(dbName, cand.names);
    if (!score) continue;
    const langBonus = cand.lang && dbLanguage && norm(cand.lang) === norm(dbLanguage) ? 0.5 : 0;
    const total = score + langBonus;
    if (!best || total > best.total) best = { cand, score, total };
  }
  return best ? { cand: best.cand, confident: best.score === 3 } : null;
}

// ---------------------------------------------------------------------------------------------
// Source 1: AniList staff search
// ---------------------------------------------------------------------------------------------
async function anilist(query, variables) {
  for (let attempt = 0; attempt < 4; attempt++) {
    const res = await fetch('https://graphql.anilist.co', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
      body: JSON.stringify({ query, variables }),
    });
    if (res.status === 429) {
      const wait = Number(res.headers.get('retry-after')) || 20;
      await sleep((wait + 1) * 1000);
      continue;
    }
    if (!res.ok) throw new Error('AniList answered HTTP ' + res.status);
    const body = await res.json();
    if (body.errors) throw new Error('AniList: ' + body.errors[0].message);
    return body.data;
  }
  throw new Error('AniList rate limit - try again in a minute');
}

async function fromAniList(name) {
  const d = await anilist(
    `query ($s: String) { Page(perPage: 8) { staff(search: $s) {
       name { full native alternative } languageV2 image { large } } } }`,
    { s: name }
  );
  return ((d.Page && d.Page.staff) || [])
    .filter((s) => s.image && s.image.large && !/default\.jpg$/.test(s.image.large))
    .map((s) => ({
      names: [s.name.full, ...(s.name.alternative || [])].filter(Boolean),
      img: s.image.large,
      lang: s.languageV2,
    }));
}

// ---------------------------------------------------------------------------------------------
// Source 2 (fallback): Jikan = MyAnimeList people
// ---------------------------------------------------------------------------------------------
async function jikan(path) {
  for (let attempt = 0; attempt < 4; attempt++) {
    const res = await fetch('https://api.jikan.moe/v4' + path);
    if (res.status === 429) {
      await sleep(2500);
      continue;
    }
    if (!res.ok) throw new Error('Jikan answered HTTP ' + res.status);
    return (await res.json()).data || [];
  }
  throw new Error('Jikan rate limit - try again in a minute');
}

async function fromJikan(name) {
  const people = await jikan('/people?limit=8&order_by=favorites&sort=desc&q=' + encodeURIComponent(name));
  return people
    .filter((p) => p.images && p.images.jpg && p.images.jpg.image_url && !/questionmark/.test(p.images.jpg.image_url))
    .map((p) => {
      const raw = p.name || '';
      const flipped = raw.includes(',') ? raw.split(',').reverse().map((x) => x.trim()).join(' ') : raw;
      const western = [p.given_name, p.family_name].filter(Boolean).join(' ');
      const eastern = [p.family_name, p.given_name].filter(Boolean).join(' ');
      return {
        names: [flipped, raw, western, eastern, ...(p.alternate_names || [])].filter(Boolean),
        img: p.images.jpg.image_url,
        lang: null,
      };
    });
}

async function lookup(name, language) {
  const problems = [];
  try {
    const m = pickPerson(name, language, await fromAniList(name));
    if (m) return { ...m, source: 'AniList' };
    problems.push('AniList: no match');
  } catch (err) {
    problems.push('AniList: ' + why(err));
  }
  try {
    await sleep(DELAY_MS);
    const m = pickPerson(name, language, await fromJikan(name));
    if (m) return { ...m, source: 'Jikan' };
    problems.push('Jikan: no match');
  } catch (err) {
    problems.push('Jikan: ' + why(err));
  }
  return { error: problems.join(' | ') };
}

// ---------------------------------------------------------------------------------------------
async function main() {
  if (typeof fetch !== 'function') {
    console.error('This script needs Node 18 or newer (for the built-in fetch).');
    process.exit(1);
  }
  const db = require('./db');

  const [all] = await db.query(
    'SELECT voice_actor_id, name, language FROM Voice_Actor ' + (ALL ? '' : 'WHERE image_url IS NULL ') + 'ORDER BY voice_actor_id'
  );
  const rows = all.filter((r) => !ONLY || r.name.toLowerCase().includes(ONLY));
  console.log(`${rows.length} voice actors to look up${APPLY ? ' (APPLY mode)' : ' (dry run)'}\n`);

  const sqlLines = [];
  const toCheck = [];
  let found = 0;

  for (let i = 0; i < rows.length; i++) {
    const r = rows[i];
    const res = await lookup(r.name, r.language);
    const label = `[${i + 1}/${rows.length}] ${r.name}`;
    if (res.error) {
      console.log(`${label}\n   --  not found (${res.error})`);
      toCheck.push(`${r.name}  [not found]`);
    } else {
      found++;
      const flag = res.confident ? '  OK  ' : ' CHECK';
      console.log(`${label}\n  ${flag} -> ${res.cand.names[0]}  (${res.source})`);
      if (!res.confident) toCheck.push(`${r.name}  ->  matched "${res.cand.names[0]}"`);
      sqlLines.push(
        `UPDATE Voice_Actor SET image_url = ${sqlStr(res.cand.img)} WHERE voice_actor_id = ${r.voice_actor_id};` +
          (res.confident ? '' : `  -- CHECK: ${r.name}: matched "${res.cand.names[0]}"`)
      );
      if (APPLY) await db.query('UPDATE Voice_Actor SET image_url = ? WHERE voice_actor_id = ?', [res.cand.img, r.voice_actor_id]);
    }
    await sleep(DELAY_MS);
  }

  fs.writeFileSync('voice_actors_preview.sql', sqlLines.join('\n') + '\n', 'utf8');
  console.log(`\nFound a picture for ${found} of ${rows.length} voice actors.`);
  console.log('Wrote voice_actors_preview.sql (you can also run it in MySQL Workbench).');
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

module.exports = { nameScore, pickPerson };