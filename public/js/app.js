// Shown as one-click helpers on the login page. Set SHOW_DEMO_HINTS to false before
// showing the site to real users. (The password is set in Second_try.sql.)
const SHOW_DEMO_HINTS = false;
const DEMO_PASSWORD = '';
const DEMO_ACCOUNTS = [
  { username: 'john_doe', role: 'Viewer' },
  { username: 'mika_sato', role: 'Viewer' },
  { username: 'demo_admin', role: 'Admin' },
  { username: 'admin_sarah', role: 'Admin' },
  { username: 'dev_alex', role: 'Developer' }
];

let accounts = [];            // every account: only loaded for the Admin "Accounts" page
let currentAccount = null;    // the logged-in account (from the server session), or null for a guest
let animeList = [];
let genreList = [];
let studioList = [];
let bookmarkList = [];

let currentPage = 'home';
let selectedAnimeId = null;
let editingAnimeId = null;     // anime currently being edited on the detail page (Admin only)
let adminAnimeList = [];       // every anime incl. soft-deleted (Manage page only)
let selectedStudioId = null;
let bookmarkFilter = 'All';    // My Bookmarks: All | Plan to watch | Watching | Completed
let studioFilter = { text: '', onlyWithData: true };
let studiosOverview = [];
let renderToken = 0;           // lets render() ignore a slow page that was replaced by a newer one
let pendingPage = null;        // the page a guest wanted before being sent to the login page
let loginNotice = '';          // short message shown above the login form
const WATCH_STATUSES = ['Plan to watch', 'Watching', 'Completed'];

// Shown when an anime has no poster (or its poster link is broken)
const FALLBACK_POSTER = 'data:image/svg+xml;utf8,' + encodeURIComponent(
  '<svg xmlns="http://www.w3.org/2000/svg" width="280" height="380" viewBox="0 0 280 380">' +
  '<rect width="280" height="380" fill="#18181c"/>' +
  '<text x="140" y="195" fill="#8a8a95" font-family="Arial, sans-serif" font-size="18" text-anchor="middle">No Poster</text>' +
  '</svg>'
);

// ------------------------------------------------------------
// SEARCH: category dropdown + search bar (state and helpers)
// `value` is what the backend/stored procedure receives.
// ------------------------------------------------------------
const SEARCH_CATEGORIES = [
  { value: 'All',          label: 'All',         placeholder: 'Search title, genre, studio, character or voice actor...' },
  { value: 'Title',        label: 'Title',       placeholder: 'Search by anime title, e.g. Death Note' },
  { value: 'Genres',       label: 'Genre',       placeholder: 'Search by genre, e.g. Action' },
  { value: 'Studios',      label: 'Studio',      placeholder: 'Search by studio, e.g. Madhouse' },
  { value: 'Voice Actors', label: 'Voice Actor', placeholder: 'Search by voice actor, e.g. Mamoru Miyano' },
  { value: 'Characters',   label: 'Character',   placeholder: 'Search by character, e.g. Eren' }
];

// results === null means "no active search" (show the normal catalogue)
let searchState = { category: 'All', query: '', results: null };
let searchRequestId = 0;       // used to ignore out-of-date responses
let searchDebounceTimer = null;

function escapeHtml(value) {
  return String(value ?? '').replace(/[&<>"']/g, ch => (
    { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[ch]
  ));
}

function getSearchCategory(value) {
  return SEARCH_CATEGORIES.find(c => c.value === value) || SEARCH_CATEGORIES[0];
}

// ---------- who is logged in? ----------
// currentAccount comes from the server (GET /api/auth/me, decided by the session cookie).
// It is null for guests = visitors who have not logged in. The server re-checks everything
// anyway; these helpers only decide what the page SHOWS.
function accountRole() { return currentAccount ? currentAccount.account_type : null; }
function isActiveAccount() { return !!currentAccount && currentAccount.account_status === 'Active'; }
function isActiveViewer() { return accountRole() === 'Viewer' && isActiveAccount(); }
function isActiveAdmin() { return accountRole() === 'Admin' && isActiveAccount(); }
function canManageAnime() { return (accountRole() === 'Admin' || accountRole() === 'Developer') && isActiveAccount(); }

function formatRating(value) { return Number(value || 0).toFixed(1); }

// "★ 9.0" badge, only when the anime has at least one review
function ratingChip(item) {
  const count = Number(item.review_count || 0);
  if (count < 1) return '';
  return `<span class="rating-chip" title="${count} review${count === 1 ? '' : 's'}">★ ${formatRating(item.avg_rating)}</span>`;
}

// Shown when you ARE logged in but your role may not use the page
function restrictedPage(role, action) {
  const who = currentAccount
    ? `You are logged in as <strong>${escapeHtml(currentAccount.username)}</strong> (${escapeHtml(currentAccount.account_type)}).`
    : '';
  return `
    <section class="container">
      <div class="empty">
        <h2>Access Restricted</h2>
        <p style="margin-top:10px;">Only <strong>${role}</strong> accounts can ${action}. ${who}</p>
      </div>
    </section>
  `;
}

// Pages a guest cannot open, and how to call them in the "please log in" message
const LOGIN_REQUIRED_PAGES = {
  bookmarks: 'My Bookmarks',
  manage: 'the Manage page',
  accounts: 'the Accounts page',
  system: 'the System page',
  account: 'your profile'
};

// Sends a guest to the login page and remembers where they wanted to go
function showLogin(notice = '') {
  if (currentPage !== 'login' && currentPage !== 'signup') {
    pendingPage = { page: currentPage, id: selectedAnimeId };
  }
  loginNotice = notice;
  navigate('login');
}

// The server says our session is gone: it expired, we logged out on another device,
// or an Admin banned the account.
function handleSessionExpired() {
  if (!currentAccount) return;
  currentAccount = null;
  bookmarkList = [];
  adminAnimeList = [];
  editingAnimeId = null;
  pendingPage = currentPage === 'login' ? null : { page: currentPage, id: selectedAnimeId };
  loginNotice = 'Your session has ended. Please log in again.';
  currentPage = 'login';
  showToast('Your session has ended. Please log in again.');
  render();
}

// Clicking (or pressing Enter on) any anime poster opens its detail page.
// One listener on #app covers every poster, including ones drawn later
// (home, search results, bookmarks).
function setupPosterClicks() {
  const app = document.getElementById('app');
  if (!app || app.dataset.posterClicks === 'on') return;
  app.dataset.posterClicks = 'on';

  const openFrom = (event) => {
    const poster = event.target && event.target.closest
      ? event.target.closest('.poster[data-anime-id]')
      : null;
    if (!poster) return false;
    navigate('detail', Number(poster.dataset.animeId));
    return true;
  };

  app.addEventListener('click', openFrom);
  app.addEventListener('keydown', (event) => {
    if (event.key !== 'Enter' && event.key !== ' ') return;
    if (openFrom(event)) event.preventDefault();
  });
}

// "Eren Yeager" -> "EY"  (shown when a character / voice actor has no picture)
function initialsOf(name) {
  const words = String(name || '').trim().split(/\s+/).filter(Boolean);
  if (!words.length) return '?';
  const letters = words.length === 1 ? words[0].slice(0, 2) : words[0][0] + words[words.length - 1][0];
  return letters.toUpperCase();
}

// Picture box: initials underneath, the image on top. If the image is missing or
// the link is broken, the image removes itself and the initials show through.
function castAvatar(url, name) {
  const img = url
    ? `<img src="${escapeHtml(url)}" alt="" loading="lazy" referrerpolicy="no-referrer" onerror="this.remove()">`
    : '';
  return `<span class="cast-avatar" aria-hidden="true"><span class="cast-initials">${escapeHtml(initialsOf(name))}</span>${img}</span>`;
}

async function apiFetch(endpoint, options = {}) {
  try {
    const res = await fetch(endpoint, {
      credentials: 'same-origin',          // sends the login cookie
      headers: { 'Content-Type': 'application/json' },
      ...options
    });

    let data;
    try {
      data = await res.json();
    } catch (parseError) {
      throw new Error(res.ok
        ? 'The server sent an unreadable answer. Try restarting the Node server.'
        : `Request failed (${res.status}).`);
    }

    if (!res.ok) {
      const message = typeof data.error === 'string' ? data.error : data.message;
      const error = new Error(message || 'API Request failed');
      error.status = res.status;
      error.code = data.code;
      // 401 on a protected route while we thought we were logged in = the session ended
      if (res.status === 401 && data.code === 'AUTH_REQUIRED' && currentAccount) {
        handleSessionExpired();
        error.message = 'Your session has ended. Please log in again.';   // so the caller's own toast says the same
      }
      throw error;
    }
    return data;
  } catch (err) {
    console.warn(`API fetch error on ${endpoint}:`, err.message);
    throw err;
  }
}

async function initApp() {
  setupPosterClicks();
  // Coming back to a tab that stayed open for hours: is the session still alive?
  document.addEventListener('visibilitychange', checkSessionStillValid);

  try {
    await loadCurrentUser();

    try { genreList = await apiFetch('/api/genres'); } catch (e) { genreList = []; }
    try { studioList = await apiFetch('/api/studios'); } catch (e) { studioList = []; }

    await refreshData();
    render();
  } catch (err) {
    console.error('Initialization error:', err);
  }
}

// Asks the server who we are (the browser sends the session cookie by itself)
async function loadCurrentUser() {
  try {
    const res = await apiFetch('/api/auth/me');
    currentAccount = res.data || null;
  } catch (e) {
    currentAccount = null;
  }
}

async function checkSessionStillValid() {
  if (document.visibilityState !== 'visible' || !currentAccount) return;
  try {
    const res = await apiFetch('/api/auth/me');
    if (!res.data) handleSessionExpired();
  } catch (e) { /* offline: try again next time */ }
}

// All accounts: Admins only (the Accounts page)
async function loadAccounts() {
  const res = await apiFetch('/api/account');
  accounts = res.data || [];
}

// The little "who am I" badge in the header
function updateUserChip() {
  const chip = document.getElementById('userChip');
  if (!chip) return;
  if (!currentAccount) {
    chip.hidden = true;
    chip.innerHTML = '';
    return;
  }
  chip.hidden = false;
  chip.title = `Logged in as ${currentAccount.username} (${currentAccount.account_type})`;
  chip.innerHTML = `
    <span class="chip-avatar">${escapeHtml(String(currentAccount.username).charAt(0).toUpperCase())}</span>
    <span class="chip-name">${escapeHtml(currentAccount.username)}</span>
    <span class="tag">${escapeHtml(currentAccount.account_type)}</span>
  `;
}

// Shows each nav button only to the roles listed in its data-roles, and marks the current page.
// Guests count as the role "guest".
function updateNav() {
  const role = accountRole() || 'guest';
  document.querySelectorAll('#navLinks button').forEach(btn => {
    if (btn.dataset.roles) btn.hidden = !btn.dataset.roles.split(',').includes(role);
    if (btn.dataset.page) {
      const current = currentPage === 'studio' ? 'studios' : currentPage;
      btn.classList.toggle('active', btn.dataset.page === current);
    }
  });
}

// The full anime list incl. soft-deleted ones (Manage page, staff only)
async function refreshAdminAnime() {
  if (accountRole() !== 'Admin' && accountRole() !== 'Developer') { adminAnimeList = []; return; }
  try {
    const allRes = await apiFetch('/api/anime/admin/all');
    adminAnimeList = allRes.data || [];
  } catch (e) {
    adminAnimeList = [];
  }
}

// The logged-in Viewer's bookmarks (the server knows who is asking from the session cookie)
async function refreshBookmarks() {
  if (accountRole() !== 'Viewer') { bookmarkList = []; return; }
  try {
    const bmRes = await apiFetch('/api/bookmarks');
    bookmarkList = bmRes.data || [];
  } catch (e) {
    bookmarkList = [];
  }
}

async function refreshData() {
  try {
    const animeRes = await apiFetch('/api/anime');            // active anime only (home, with ratings) - public
    animeList = animeRes.data || [];
  } catch (e) {
    animeList = [];
  }
  await refreshAdminAnime();
  await refreshBookmarks();
}

function navigate(page, id = null) {
  currentPage = page;
  selectedAnimeId = id;
  if (page === 'studio') selectedStudioId = id;
  editingAnimeId = null;
  if (page !== 'login') loginNotice = '';
  const navLinks = document.getElementById('navLinks');
  if (navLinks) navLinks.classList.remove('open');
  render();
  window.scrollTo({ top: 0, behavior: 'smooth' });
}

function toggleMenu() {
  const navLinks = document.getElementById('navLinks');
  if (navLinks) navLinks.classList.toggle('open');
}

function showToast(msg) {
  const toast = document.getElementById('toast');
  if (!toast) return;
  toast.textContent = msg;
  toast.classList.add('show');
  setTimeout(() => toast.classList.remove('show'), 2500);
}

function isBookmarked(animeId) {
  return bookmarkList.some(b => b.anime_id === animeId);
}

async function toggleBookmark(animeId) {
  if (!currentAccount) {
    showLogin('Please log in to save anime to your bookmarks.');
    return;
  }
  if (!isActiveViewer()) {
    showToast('Only Viewer accounts can bookmark anime.');
    return;
  }

  try {
    const res = await apiFetch('/api/bookmarks/toggle', {
      method: 'POST',
      body: JSON.stringify({ anime_id: animeId })
    });
    showToast(`Bookmark ${res.action}`);
    await refreshData();
    render();
  } catch (err) {
    showToast(err.message || 'Failed to update bookmark');
  }
}

function watchSelect(animeId, current) {
  return `
    <select class="watch-select" aria-label="Watch status" onchange="changeWatchStatus(${animeId}, this.value)">
      ${WATCH_STATUSES.map(s => `<option value="${s}" ${s === current ? 'selected' : ''}>${s}</option>`).join('')}
    </select>
  `;
}

function animeCard(item) {
  const posterSrc = item.poster_url || FALLBACK_POSTER;
  const genresArr = item.genres ? item.genres.split(', ') : [];

  // On My Bookmarks every card shows its watch status (a dropdown, or a tag if the account is banned)
  const watchRow = (currentPage === 'bookmarks' && item.watch_status)
    ? `<div class="watch-row">${isActiveViewer() ? watchSelect(item.anime_id, item.watch_status) : `<span class="tag">${escapeHtml(item.watch_status)}</span>`}</div>`
    : '';

  return `
    <article class="anime-card">
      <div class="poster" data-anime-id="${item.anime_id}" role="link" tabindex="0"
           title="View details" aria-label="View details for ${escapeHtml(item.title)}">
        <img class="poster-image" src="${escapeHtml(posterSrc)}" alt="${escapeHtml(item.title)}"
             onerror="this.onerror=null;this.src=FALLBACK_POSTER">
        <div class="poster-title">${escapeHtml(item.title)}</div>
      </div>
      <div class="card-body">
        <h3>${escapeHtml(item.title)}</h3>
        <div class="muted">${escapeHtml(item.release_year)} · ${escapeHtml(item.release_type)}${ratingChip(item)}</div>
        <div class="genres">
          ${genresArr.map(g => `<span class="tag">${escapeHtml(g)}</span>`).join('')}
        </div>
        ${matchNote(item)}
        ${watchRow}
        <div class="card-actions">
          <button class="primary" onclick="navigate('detail', ${item.anime_id})">Details</button>
          ${(isActiveViewer() || !currentAccount) ? `
            <button class="secondary" onclick="toggleBookmark(${item.anime_id})">
              ${isBookmarked(item.anime_id) ? '★ Saved' : '☆ Save'}
            </button>
          ` : ''}
        </div>
      </div>
    </article>
  `;
}

function renderSearchBox() {
  const cat = getSearchCategory(searchState.category);
  return `
    <form class="search-box" id="searchForm" role="search" autocomplete="off" onsubmit="handleSearchSubmit(event)">
      <select id="searchCategory" class="search-category" aria-label="Search category" onchange="handleCategoryChange(this.value)">
        ${SEARCH_CATEGORIES.map(c => `
          <option value="${c.value}" ${c.value === searchState.category ? 'selected' : ''}>${c.label}</option>
        `).join('')}
      </select>
      <input id="homeSearch" type="search" placeholder="${escapeHtml(cat.placeholder)}"
             value="${escapeHtml(searchState.query)}" aria-label="Search anime" oninput="handleSearchInput()" />
      <button type="submit" aria-label="Search">⌕</button>
    </form>
  `;
}

function homeHeadingText() {
  if (searchState.results === null) return 'Featured Anime';
  const cat = getSearchCategory(searchState.category);
  return searchState.category === 'All'
    ? `Results for "${searchState.query}"`
    : `Results for "${searchState.query}" in ${cat.label}`;
}

function homeCountText() {
  return searchState.results === null
    ? `${animeList.length} titles`
    : `${searchState.results.length} found`;
}

function homeGridHtml() {
  if (searchState.results === null) {
    return animeList.length
      ? animeList.map(animeCard).join('')
      : '<div class="empty">No anime records available in database.</div>';
  }
  if (searchState.results.length) return searchState.results.map(animeCard).join('');

  const cat = getSearchCategory(searchState.category);
  const scope = searchState.category === 'All' ? '' : ` in ${cat.label}`;
  return `<div class="empty">No anime found for "${escapeHtml(searchState.query)}"${scope}.<br>Try another keyword or a different category.</div>`;
}

function renderHome() {
  return `
    <section class="hero">
      <div class="hero-content">
        <h1>Discover your next <span>favorite anime.</span></h1>
        <p>Search anime, explore genres, read reviews, and save your watchlist with YourAnimeList.</p>
        ${renderSearchBox()}
      </div>
    </section>

    <section class="container">
      <div class="section-heading">
        <h2 id="homeHeading"></h2>
        <span class="search-summary">
          <span class="muted" id="homeCount"></span>
          <button type="button" class="secondary search-clear" id="searchClear" onclick="clearSearch()">✕ Clear search</button>
        </span>
      </div>
      <div class="anime-grid" id="homeGrid"></div>
    </section>
  `;
}

// Fills heading / count / grid / clear button from searchState.
// Updates the DOM in place so the search input keeps focus while typing.
function updateHomeResults() {
  const grid = document.getElementById('homeGrid');
  if (!grid) return;                                   // user is on another page
  const heading = document.getElementById('homeHeading');
  const count = document.getElementById('homeCount');
  const clearBtn = document.getElementById('searchClear');
  if (heading) heading.textContent = homeHeadingText();
  if (count) count.textContent = homeCountText();
  if (clearBtn) clearBtn.hidden = searchState.results === null;
  grid.innerHTML = homeGridHtml();
}

// Small "why did this match?" line shown on search-result cards.
function matchNote(item) {
  const parts = [];
  if (item.hit_studio) parts.push(`Studio: ${escapeHtml(item.studio_name)}`);
  if (item.hit_genres) parts.push(`Genre: ${escapeHtml(item.hit_genres)}`);
  if (item.hit_characters) parts.push(`Character: ${escapeHtml(item.hit_characters)}`);
  if (item.hit_voice_actors) parts.push(`Voice Actor: ${escapeHtml(item.hit_voice_actors)}`);
  if (!parts.length) return '';
  return `<div class="match-note">${parts.map(p => `<span>${p}</span>`).join('')}</div>`;
}

function handleSearchSubmit(event) {
  event.preventDefault();
  clearTimeout(searchDebounceTimer);
  runSearch();
}

// Search-as-you-type, waits 300 ms after the last keystroke
function handleSearchInput() {
  clearTimeout(searchDebounceTimer);
  searchDebounceTimer = setTimeout(runSearch, 300);
}

function handleCategoryChange(value) {
  searchState.category = value;
  const input = document.getElementById('homeSearch');
  if (input) input.placeholder = getSearchCategory(value).placeholder;
  if (input && input.value.trim()) runSearch();        // re-run with the new category
}

async function runSearch() {
  const input = document.getElementById('homeSearch');
  const query = input ? input.value.trim() : searchState.query;
  searchState.query = query;
  const requestId = ++searchRequestId;

  if (!query) {                                        // empty box -> back to the catalogue
    searchState.results = null;
    updateHomeResults();
    return;
  }

  try {
    const params = new URLSearchParams({ category: searchState.category, q: query });
    const res = await apiFetch(`/api/anime/search?${params.toString()}`);
    if (requestId !== searchRequestId) return;         // a newer search replaced this one
    searchState.results = res.data || [];
    updateHomeResults();
  } catch (err) {
    if (requestId !== searchRequestId) return;
    showToast(`Search failed: ${err.message}`);
  }
}

function clearSearch() {
  clearTimeout(searchDebounceTimer);
  searchRequestId++;
  searchState.query = '';
  searchState.results = null;
  const input = document.getElementById('homeSearch');
  if (input) { input.value = ''; input.focus(); }
  updateHomeResults();
}

function renderManage() {
  if (!canManageAnime()) {
    return `
      <section class="container">
        <div class="empty">
          <h2>Access Restricted</h2>
          <p style="margin-top: 10px;">Please log in with an <strong>Admin</strong> or <strong>Developer</strong> account to manage records.</p>
        </div>
      </section>
    `;
  }

  return `
    <section class="container">
      <h1 class="page-title">Manage Anime</h1>

      <div class="panel">
        <h2>Add Anime (Stored Procedure)</h2>
        <form onsubmit="handleAddAnime(event)">
          <p class="required-note"><span class="req" aria-hidden="true">*</span> = required field</p>
          <div class="form-grid" style="margin-top:15px;">
            <div class="form-group">
              <label>Anime Title <span class="req" aria-hidden="true">*</span></label>
              <input name="title" required placeholder="e.g. Bleach" />
            </div>

            <div class="form-group">
              <label>Release Year <span class="req" aria-hidden="true">*</span></label>
              <input name="release_year" type="number" min="1900" max="2100" value="2024" required />
            </div>

            <div class="form-group">
              <label>Release Type <span class="req" aria-hidden="true">*</span></label>
              <select name="release_type" required>
                <option value="TV">TV</option>
                <option value="Movie">Movie</option>
                <option value="OVA">OVA</option>
                <option value="ONA">ONA</option>
                <option value="Special">Special</option>
              </select>
            </div>

            <div class="form-group">
              <label>Studio <span class="req" aria-hidden="true">*</span></label>
              <select name="studio_id" required>
                ${studioList.length ? studioList.map(s => `<option value="${s.studio_id}">${escapeHtml(s.name)}</option>`).join('') : '<option value="1">Default Studio</option>'}
              </select>
            </div>

            <div class="form-group full">
              <label>Poster Image URL</label>
              <input name="poster_url" placeholder="https://..." />
            </div>

            <div class="form-group full">
              <label>Genres (Select multiple)</label>
              <div class="genre-checkbox-grid">
                ${genreList.map(g => `
                  <label class="genre-checkbox-item">
                    <input type="checkbox" name="genre_ids" value="${g.genre_id}">
                    <span>${escapeHtml(g.genre_name)}</span>
                  </label>
                `).join('')}
              </div>
            </div>

            <div class="form-group full">
              <label>Synopsis <span class="req" aria-hidden="true">*</span></label>
              <textarea name="synopsis" required></textarea>
            </div>

            <div class="form-group full">
              <label>Characters &amp; Voice Actors (optional)</label>
              <div id="castRows" class="cast-rows"></div>
              <button type="button" class="secondary cast-add" onclick="addCastRow()">+ Add Character</button>
              <small class="muted">Voice actors that already exist (same name and language) are reused; new ones are created automatically. Picture URLs are optional.</small>
            </div>
          </div>

          <button class="primary" style="margin-top:20px;">Add Anime Record</button>
        </form>
      </div>

      <div class="panel">
        <h2>Anime Records Directory</h2>
        <div class="table-wrapper" style="margin-top:15px;">
          <table>
            <thead>
              <tr>
                <th>Title</th>
                <th>Year</th>
                <th>Type</th>
                <th>Status</th>
                <th>Actions</th>
              </tr>
            </thead>
            <tbody>
              ${adminAnimeList.map(item => `
                <tr class="${item.is_deleted ? 'deleted-row' : ''}">
                  <td><strong>${escapeHtml(item.title)}</strong></td>
                  <td>${item.release_year}</td>
                  <td>${item.release_type}</td>
                  <td>
                    ${item.is_deleted 
                      ? '<span class="deleted-badge">Soft-Deleted</span>' 
                      : '<span class="active-badge">Active</span>'}
                  </td>
                  <td>
                    ${!item.is_deleted ? `
                      <button class="secondary" onclick="navigate('detail', ${item.anime_id})">View</button>
                      <button class="danger" onclick="softDeleteAnime(${item.anime_id})">Soft Delete</button>
                    ` : `
                      <button class="primary" onclick="restoreAnime(${item.anime_id})">Restore</button>
                    `}
                  </td>
                </tr>
              `).join('')}
            </tbody>
          </table>
        </div>
      </div>
    </section>
  `;
}

const CHARACTER_ROLES = ['Protagonist', 'Main', 'Antagonist', 'Supporting'];
const VOICE_PRIORITIES = ['Main', 'Supporting', 'Guest'];

// Adds one empty "character + voice actor" row to a form.
// holderId: 'castRows' (Add Anime form) or 'editCastRows' (Edit panel on the detail page)
function addCastRow(holderId = 'castRows') {
  const holder = document.getElementById(holderId);
  if (!holder) return;
  const row = document.createElement('div');
  row.className = 'cast-row';
  row.innerHTML = `
    <input class="cast-name" placeholder="Character name" />
    <select class="cast-role" aria-label="Character role">
      ${CHARACTER_ROLES.map(r => `<option value="${r}" ${r === 'Main' ? 'selected' : ''}>${r}</option>`).join('')}
    </select>
    <input class="cast-va" placeholder="Voice actor name" />
    <input class="cast-lang" placeholder="Language" value="Japanese" />
    <select class="cast-priority" aria-label="Voice role priority">
      ${VOICE_PRIORITIES.map(r => `<option value="${r}">${r}</option>`).join('')}
    </select>
    <button type="button" class="danger cast-remove" aria-label="Remove row" onclick="this.closest('.cast-row').remove()">✕</button>
    <div class="cast-row-images">
      <input class="cast-char-image" placeholder="Character image URL (optional)" />
      <input class="cast-va-image" placeholder="Voice actor image URL (optional)" />
    </div>
  `;
  holder.appendChild(row);
  row.querySelector('.cast-name').focus();
}

// Reads every row inside a form; rows with no character name are ignored
function collectCastRows(form) {
  return Array.from(form.querySelectorAll('.cast-row'))
    .map(row => ({
      name: row.querySelector('.cast-name').value.trim(),
      role_type: row.querySelector('.cast-role').value,
      image_url: row.querySelector('.cast-char-image').value.trim(),
      voice_actor: row.querySelector('.cast-va').value.trim(),
      language: row.querySelector('.cast-lang').value.trim() || 'Japanese',
      voice_actor_image_url: row.querySelector('.cast-va-image').value.trim(),
      role_priority: row.querySelector('.cast-priority').value
    }))
    .filter(c => c.name);
}

async function handleAddAnime(event) {
  event.preventDefault();
  if (!canManageAnime()) { showToast('Only an active Admin or Developer account can add anime.'); return; }
  const form = event.target;
  const fd = new FormData(form);

  const payload = {
    title: fd.get('title').trim(),
    release_type: fd.get('release_type'),
    release_year: parseInt(fd.get('release_year'), 10),
    synopsis: fd.get('synopsis'),
    poster_url: (fd.get('poster_url') || '').trim() || null,
    studio_id: parseInt(fd.get('studio_id'), 10),
    genre_ids: fd.getAll('genre_ids').map(Number),
    characters: collectCastRows(form)
  };

  try {
    await apiFetch('/api/anime', { method: 'POST', body: JSON.stringify(payload) });
    showToast('Anime added successfully');
    form.reset();
    const castHolder = document.getElementById('castRows');
    if (castHolder) castHolder.innerHTML = '';
    await refreshData();
    render();
  } catch (err) {
    showToast(err.message || 'Failed to add anime');
  }
}

async function softDeleteAnime(id) {
  if (!canManageAnime()) { showToast('Only an active Admin or Developer account can do that.'); return; }
  if (!confirm('Are you sure you want to soft-delete this anime?')) return;
  try {
    await apiFetch(`/api/anime/${id}`, { method: 'DELETE' });
    showToast('Anime soft-deleted');
    await refreshData();
    render();
  } catch (err) { showToast(err.message || 'Soft delete failed'); }
}

async function restoreAnime(id) {
  if (!canManageAnime()) { showToast('Only an active Admin or Developer account can do that.'); return; }
  try {
    await apiFetch(`/api/anime/${id}/restore`, { method: 'PUT' });
    showToast('Anime restored');
    await refreshData();
    render();
  } catch (err) { showToast(err.message || 'Restore failed'); }
}

// Groups the flat character/voice rows (one row per character-voice pair) by character
function groupCast(rows) {
  const byCharacter = new Map();
  rows.forEach(r => {
    if (!byCharacter.has(r.character_id)) {
      byCharacter.set(r.character_id, {
        id: r.character_id, name: r.character_name, role: r.role_type,
        image: r.character_image_url || '', actors: []
      });
    }
    if (r.voice_actor_id) {
      byCharacter.get(r.character_id).actors.push({
        id: r.voice_actor_id, name: r.voice_actor_name, language: r.language,
        priority: r.role_priority, image: r.voice_actor_image_url || ''
      });
    }
  });
  return Array.from(byCharacter.values());
}

function renderCast(rows) {
  if (!rows.length) {
    return '<p class="muted" style="margin-top:15px;">No characters or voice actors listed for this anime yet.</p>';
  }

  return `
    <div class="cast-grid">
      ${groupCast(rows).map(c => `
        <div class="cast-card">
          <div class="cast-character">
            ${castAvatar(c.image, c.name)}
            <div class="cast-text">
              <strong>${escapeHtml(c.name)}</strong>
              <span class="muted">${escapeHtml(c.role)}</span>
            </div>
          </div>
          <div class="cast-actors">
            ${c.actors.length ? c.actors.map(a => `
              <div class="cast-actor">
                <div class="cast-text">
                  <strong>${escapeHtml(a.name)}</strong>
                  <span class="muted">${escapeHtml(a.language)}${a.priority ? ' · ' + escapeHtml(a.priority) : ''}</span>
                </div>
                ${castAvatar(a.image, a.name)}
              </div>
            `).join('') : '<span class="muted">No voice actor listed</span>'}
          </div>
        </div>
      `).join('')}
    </div>
  `;
}

// Admin-only editing panel shown on the detail page after pressing "Edit Anime"
function renderEditPanel(item) {
  const selectedGenres = new Set(String(item.genre_ids || '').split(',').filter(Boolean).map(Number));
  const castGroups = groupCast(item.characters || []);
  const types = ['TV', 'Movie', 'OVA', 'ONA', 'Special'];

  const studioOptions = studioList.length
    ? studioList.map(s => `<option value="${s.studio_id}" ${s.studio_id === item.studio_id ? 'selected' : ''}>${escapeHtml(s.name)}</option>`).join('')
    : `<option value="${item.studio_id}" selected>${escapeHtml(item.studio_name || 'Current studio')}</option>`;

  return `
    <div class="panel edit-panel" id="editPanel">
      <h2>Edit Anime</h2>
      <p class="muted" style="margin-top:6px;">Change the details, add pictures for the cast, or add more characters and voice actors. Nothing is saved until you press Save Changes.</p>

      <form onsubmit="handleEditAnime(event, ${item.anime_id})">
        <p class="required-note"><span class="req" aria-hidden="true">*</span> = required field</p>
        <div class="form-grid" style="margin-top:15px;">
          <div class="form-group">
            <label>Anime Title <span class="req" aria-hidden="true">*</span></label>
            <input name="title" required maxlength="150" value="${escapeHtml(item.title)}" />
          </div>
          <div class="form-group">
            <label>Release Year <span class="req" aria-hidden="true">*</span></label>
            <input name="release_year" type="number" min="1900" max="2100" required value="${escapeHtml(item.release_year)}" />
          </div>
          <div class="form-group">
            <label>Release Type <span class="req" aria-hidden="true">*</span></label>
            <select name="release_type" required>
              ${types.map(t => `<option value="${t}" ${t === item.release_type ? 'selected' : ''}>${t}</option>`).join('')}
            </select>
          </div>
          <div class="form-group">
            <label>Studio <span class="req" aria-hidden="true">*</span></label>
            <select name="studio_id" required>${studioOptions}</select>
          </div>
          <div class="form-group full">
            <label>Poster Image URL</label>
            <input name="poster_url" placeholder="https://..." value="${escapeHtml(item.poster_url || '')}" />
          </div>
          <div class="form-group full">
            <label>Genres</label>
            <div class="genre-checkbox-grid">
              ${genreList.map(g => `
                <label class="genre-checkbox-item">
                  <input type="checkbox" name="genre_ids" value="${g.genre_id}" ${selectedGenres.has(g.genre_id) ? 'checked' : ''}>
                  <span>${escapeHtml(g.genre_name)}</span>
                </label>
              `).join('')}
            </div>
          </div>
          <div class="form-group full">
            <label>Synopsis <span class="req" aria-hidden="true">*</span></label>
            <textarea name="synopsis" required>${escapeHtml(item.synopsis || '')}</textarea>
          </div>
        </div>

        <h3 class="edit-subtitle">Pictures for the current cast</h3>
        ${castGroups.length ? castGroups.map(c => `
          <div class="cast-edit-card">
            <div class="cast-edit-person">
              ${castAvatar(c.image, c.name)}
              <div class="cast-text">
                <strong>${escapeHtml(c.name)}</strong>
                <span class="muted">Character · ${escapeHtml(c.role)}</span>
              </div>
              <input class="edit-char-image" data-character-id="${c.id}" placeholder="Character image URL" value="${escapeHtml(c.image)}" />
            </div>
            ${c.actors.map(a => `
              <div class="cast-edit-person">
                ${castAvatar(a.image, a.name)}
                <div class="cast-text">
                  <strong>${escapeHtml(a.name)}</strong>
                  <span class="muted">Voice actor · ${escapeHtml(a.language)}</span>
                </div>
                <input class="edit-va-image" data-voice-actor-id="${a.id}" placeholder="Voice actor image URL" value="${escapeHtml(a.image)}" />
              </div>
            `).join('')}
          </div>
        `).join('') : '<p class="muted">No characters yet. Add some below.</p>'}

        <h3 class="edit-subtitle">Add more characters &amp; voice actors</h3>
        <div id="editCastRows" class="cast-rows"></div>
        <button type="button" class="secondary cast-add" onclick="addCastRow('editCastRows')">+ Add Character</button>
        <small class="muted">Typing a character that already exists adds the voice actor to that character (for example an English dub). Existing voice actors (same name and language) are reused.</small>

        <div class="edit-actions">
          <button class="primary">Save Changes</button>
          <button type="button" class="secondary" onclick="toggleEditMode(${item.anime_id})">Cancel</button>
        </div>
      </form>
    </div>
  `;
}

async function toggleEditMode(animeId) {
  editingAnimeId = editingAnimeId === animeId ? null : animeId;
  await render();
  const panel = document.getElementById('editPanel');
  if (panel && panel.scrollIntoView) panel.scrollIntoView({ behavior: 'smooth', block: 'start' });
}

async function handleEditAnime(event, animeId) {
  event.preventDefault();
  if (!isActiveAdmin()) {
    showToast('Only an active Admin account can edit anime.');
    return;
  }

  const form = event.target;
  const fd = new FormData(form);

  // Pictures of the existing cast (a voice actor shown twice keeps the last value typed)
  const characterImages = Array.from(form.querySelectorAll('.edit-char-image'))
    .map(input => ({ character_id: Number(input.dataset.characterId), image_url: input.value.trim() }));
  const voiceActorImages = new Map();
  form.querySelectorAll('.edit-va-image').forEach(input => {
    voiceActorImages.set(Number(input.dataset.voiceActorId), input.value.trim());
  });

  const payload = {
    title: fd.get('title').trim(),
    release_type: fd.get('release_type'),
    release_year: parseInt(fd.get('release_year'), 10),
    synopsis: fd.get('synopsis'),
    poster_url: (fd.get('poster_url') || '').trim() || null,
    studio_id: parseInt(fd.get('studio_id'), 10),
    genre_ids: fd.getAll('genre_ids').map(Number),
    character_images: characterImages,
    voice_actor_images: Array.from(voiceActorImages, ([voice_actor_id, image_url]) => ({ voice_actor_id, image_url })),
    characters: collectCastRows(form)
  };

  try {
    await apiFetch(`/api/anime/${animeId}`, { method: 'PUT', body: JSON.stringify(payload) });
    editingAnimeId = null;
    showToast('Anime updated successfully');
    await refreshData();
    await render();
    window.scrollTo({ top: 0, behavior: 'smooth' });
  } catch (err) {
    showToast(err.message || 'Failed to update anime');
  }
}

// ===================================================================
// ANIME DETAIL PAGE
// ===================================================================
function renderStaff(staff) {
  if (!staff.length) {
    return '<p class="muted" style="margin-top:15px;">No staff are listed for this studio yet.</p>';
  }
  return `
    <div class="staff-grid">
      ${staff.map(p => `
        <div class="staff-card">
          ${castAvatar(null, p.name)}
          <div class="cast-text">
            <strong>${escapeHtml(p.name)}</strong>
            <span class="muted">${escapeHtml(p.role)}</span>
          </div>
        </div>
      `).join('')}
    </div>
  `;
}

async function renderDetail() {
  try {
    const detailRes = await apiFetch(`/api/anime/${selectedAnimeId}`);
    const item = detailRes.data;
    const reviews = item.reviews || [];
    const staff = item.staff || [];
    const castHtml = renderCast(item.characters || []);

    const viewerActive = isActiveViewer();
    const canEdit = isActiveAdmin();
    const isEditing = canEdit && editingAnimeId === item.anime_id;
    const myReview = viewerActive ? reviews.find(r => r.viewer_id === currentAccount.account_id) : null;
    const myBookmark = viewerActive ? bookmarkList.find(b => b.anime_id === item.anime_id) : null;
    const reviewCount = Number(item.review_count || 0);
    const orderedReviews = myReview ? [myReview, ...reviews.filter(r => r !== myReview)] : reviews;

    let reviewForm;
    if (viewerActive) {
      reviewForm = `
        <form id="reviewForm" onsubmit="handleReviewSubmit(event, ${item.anime_id})" style="margin-top:22px;">
          <p class="required-note"><span class="req" aria-hidden="true">*</span> = required field</p>
          <h3 class="edit-subtitle" style="margin-top:0;">${myReview ? 'Update your review' : 'Write a review'}</h3>
          <div class="form-grid">
            <div class="form-group">
              <label>Rating (1-10) <span class="req" aria-hidden="true">*</span></label>
              <select name="rating_score" required>
                ${Array.from({ length: 10 }, (_, i) => `<option value="${i + 1}" ${myReview && Number(myReview.rating_score) === i + 1 ? 'selected' : ''}>${i + 1}/10</option>`).join('')}
              </select>
            </div>
            <div class="form-group full">
              <label>Review Text <span class="req" aria-hidden="true">*</span></label>
              <textarea name="review_text" required maxlength="2000" placeholder="Write your review here...">${escapeHtml(myReview ? myReview.review_text : '')}</textarea>
            </div>
          </div>
          <button class="primary" style="margin-top:15px;">${myReview ? 'Update Review' : 'Submit Review'}</button>
        </form>
      `;
    } else if (!currentAccount) {
      reviewForm = `<p class="muted" style="margin-top:15px;">Want to share your opinion? <button type="button" class="link-button" onclick="showLogin('Please log in to write a review.')">Log in</button> or <button type="button" class="link-button" onclick="navigate('signup')">sign up</button> to rate and review this anime.</p>`;
    } else {
      reviewForm = `<p class="muted" style="margin-top:15px;">Only Viewer accounts can post reviews. You are logged in as ${escapeHtml(currentAccount.account_type)}.</p>`;
    }

    return `
      <section class="container">
        <button class="secondary" onclick="navigate('home')">← Back to Home</button>

        <div class="panel detail-layout" style="margin-top:20px;">
          <div class="detail-poster">
            <img src="${escapeHtml(item.poster_url || FALLBACK_POSTER)}" alt="${escapeHtml(item.title)}"
                 onerror="this.onerror=null;this.src=FALLBACK_POSTER">
          </div>

          <div class="detail-content">
            <h1>${escapeHtml(item.title)}</h1>
            <div class="muted">${escapeHtml(item.release_year)} · ${escapeHtml(item.release_type)} · Studio:
              <button type="button" class="link-button" onclick="navigate('studio', ${item.studio_id})">${escapeHtml(item.studio_name || 'N/A')}</button>
            </div>
            <div class="genres">
              ${(item.genres ? item.genres.split(', ') : []).map(g => `<span class="tag">${escapeHtml(g)}</span>`).join('')}
            </div>
            <div class="rating-summary">
              ${reviewCount
                ? `<span class="rating-big">★ ${formatRating(item.avg_rating)}</span><span class="muted">/ 10 · ${reviewCount} review${reviewCount === 1 ? '' : 's'}</span>`
                : '<span class="muted">No ratings yet</span>'}
            </div>
            <p style="margin: 20px 0; line-height: 1.6; white-space: pre-line;">${item.synopsis ? escapeHtml(item.synopsis) : 'No synopsis available.'}</p>

            <div class="detail-actions">
              ${!currentAccount ? `<button class="primary" onclick="toggleBookmark(${item.anime_id})">☆ Add Bookmark</button>` : ''}
              ${viewerActive ? `
                <button class="primary" onclick="toggleBookmark(${item.anime_id})">
                  ${isBookmarked(item.anime_id) ? '★ Remove Bookmark' : '☆ Add Bookmark'}
                </button>
                ${myBookmark ? `
                  <label class="watch-inline"><span class="muted">Watch status</span>${watchSelect(item.anime_id, myBookmark.watch_status)}</label>
                ` : ''}
              ` : ''}
              ${canEdit ? `
                <button class="${isEditing ? 'secondary' : 'primary'}" id="editAnimeBtn" onclick="toggleEditMode(${item.anime_id})">
                  ${isEditing ? '✕ Cancel Editing' : '✎ Edit Anime'}
                </button>
              ` : ''}
            </div>
          </div>
        </div>

        ${isEditing ? renderEditPanel(item) : ''}

        <div class="panel">
          <h2>Characters &amp; Voice Actors</h2>
          ${castHtml}
        </div>

        <div class="panel">
          <h2>Studio Staff</h2>
          <p class="muted" style="margin-top:4px;">People who work at
            <button type="button" class="link-button" onclick="navigate('studio', ${item.studio_id})">${escapeHtml(item.studio_name || 'this studio')}</button>
          </p>
          ${renderStaff(staff)}
        </div>

        <div class="panel">
          <h2>Viewer Reviews</h2>
          ${orderedReviews.length ? orderedReviews.map(r => {
            const mine = myReview && r === myReview;
            return `
              <div class="review ${mine ? 'review-mine' : ''}">
                <strong>${escapeHtml(r.username)}</strong>${mine ? ' <span class="tag">Your review</span>' : ''}
                <span class="muted"> — Rating: ${escapeHtml(r.rating_score)}/10${r.updated_at ? ' · ' + escapeHtml(r.updated_at) : ''}</span>
                <p style="white-space: pre-line;">${escapeHtml(r.review_text || '')}</p>
                ${mine ? `
                  <div class="review-actions">
                    <button type="button" class="secondary" onclick="focusReviewForm()">✎ Edit</button>
                    <button type="button" class="danger" onclick="deleteMyReview(${item.anime_id})">Delete</button>
                  </div>
                ` : ''}
              </div>
            `;
          }).join('') : '<p class="muted" style="margin-top:15px;">No reviews yet for this Anime.</p>'}

          ${reviewForm}
        </div>
      </section>
    `;
  } catch (err) {
    return `<section class="container"><div class="empty">Failed to load anime details.</div></section>`;
  }
}

// ---------- reviews ----------
async function handleReviewSubmit(event, animeId) {
  event.preventDefault();
  if (!isActiveViewer()) { showToast('Only active Viewers can post reviews.'); return; }
  const form = new FormData(event.target);

  const payload = {
    anime_id: animeId,
    rating_score: Number(form.get('rating_score')),
    review_text: form.get('review_text')
  };

  try {
    const res = await apiFetch('/api/reviews', { method: 'POST', body: JSON.stringify(payload) });
    showToast(res.message || 'Review saved');
    await refreshData();      // so the home cards show the new average too
    await render();
  } catch (err) { showToast(err.message || 'Failed to submit review'); }
}

function focusReviewForm() {
  const form = document.getElementById('reviewForm');
  if (form && form.scrollIntoView) form.scrollIntoView({ behavior: 'smooth', block: 'center' });
  const field = form && form.querySelector ? form.querySelector('textarea') : null;
  if (field) field.focus();
}

async function deleteMyReview(animeId) {
  if (!isActiveViewer()) return;
  if (!confirm('Delete your review of this anime?')) return;
  try {
    await apiFetch('/api/reviews', {
      method: 'DELETE',
      body: JSON.stringify({ anime_id: animeId })
    });
    showToast('Review deleted');
    await refreshData();
    await render();
  } catch (err) { showToast(err.message || 'Failed to delete review'); }
}

// ===================================================================
// MY BOOKMARKS + WATCH STATUS
// ===================================================================
async function changeWatchStatus(animeId, status) {
  if (!isActiveViewer()) { showToast('Only active Viewers can change a watch status.'); return; }
  try {
    await apiFetch('/api/bookmarks/status', {
      method: 'PUT',
      body: JSON.stringify({ anime_id: animeId, watch_status: status })
    });
    const entry = bookmarkList.find(b => b.anime_id === animeId);
    if (entry) entry.watch_status = status;
    showToast(`Marked as "${status}"`);
    await render();
  } catch (err) {
    showToast(err.message || 'Failed to update watch status');
    await refreshData();
    await render();
  }
}

function setBookmarkFilter(status) {
  bookmarkFilter = status;
  render();
}

function renderBookmarks() {
  if (accountRole() !== 'Viewer') return restrictedPage('Viewer', 'manage bookmarks');

  const counts = { All: bookmarkList.length };
  WATCH_STATUSES.forEach(st => { counts[st] = bookmarkList.filter(b => b.watch_status === st).length; });
  const visible = bookmarkFilter === 'All' ? bookmarkList : bookmarkList.filter(b => b.watch_status === bookmarkFilter);

  return `
    <section class="container">
      <div class="section-heading">
        <h1 class="page-title">My Bookmarks</h1>
        <span class="tag">${bookmarkList.length} saved</span>
      </div>

      <div class="chip-row">
        ${['All', ...WATCH_STATUSES].map(st => `
          <button type="button" class="chip ${st === bookmarkFilter ? 'active' : ''}" onclick="setBookmarkFilter('${st}')">${st}<span>${counts[st]}</span></button>
        `).join('')}
      </div>

      ${visible.length ? `
        <div class="anime-grid">
          ${visible.map(animeCard).join('')}
        </div>
      ` : bookmarkList.length ? `
        <div class="empty">
          <h2>Nothing marked "${escapeHtml(bookmarkFilter)}" yet</h2>
          <p style="margin: 10px 0;">Change an anime's watch status from its card, or pick another filter above.</p>
        </div>
      ` : `
        <div class="empty">
          <h2>No bookmarked anime</h2>
          <p style="margin: 10px 0;">Browse the home catalog to save titles to your personal list.</p>
          <button class="primary" onclick="navigate('home')">Explore Catalog</button>
        </div>
      `}
    </section>
  `;
}

// ===================================================================
// STUDIOS (uses the Studio, Staff and Hire tables)
// ===================================================================
function studioMatches(s) {
  const text = studioFilter.text.trim().toLowerCase();
  if (text && !String(s.name).toLowerCase().includes(text)) return false;
  if (studioFilter.onlyWithData && !(Number(s.anime_count) > 0 || Number(s.staff_count) > 0 || Number(s.voice_actor_count) > 0)) return false;
  return true;
}

function studioGridHtml() {
  const list = studiosOverview.filter(studioMatches);
  if (!list.length) return '<div class="empty">No studios match your filter.</div>';
  return list.map(s => `
    <button type="button" class="studio-card" onclick="navigate('studio', ${s.studio_id})">
      <h3>${escapeHtml(s.name)}</h3>
      <span class="muted">Founded ${escapeHtml(s.founded_year)}</span>
      <span class="studio-stats">
        <span class="tag">${Number(s.anime_count)} anime</span>
        <span class="tag">${Number(s.staff_count)} staff</span>
        <span class="tag">${Number(s.voice_actor_count)} voice actors</span>
      </span>
    </button>
  `).join('');
}

function handleStudioFilter(value) {
  studioFilter.text = value;
  const grid = document.getElementById('studioGrid');
  if (grid) grid.innerHTML = studioGridHtml();
}

function toggleStudioData(checked) {
  studioFilter.onlyWithData = checked;
  const grid = document.getElementById('studioGrid');
  if (grid) grid.innerHTML = studioGridHtml();
}

async function renderStudios() {
  try {
    const res = await apiFetch('/api/studios/overview');
    studiosOverview = res.data || [];
  } catch (err) {
    return `<section class="container"><div class="empty">Failed to load studios.</div></section>`;
  }

  return `
    <section class="container">
      <h1 class="page-title">Studios</h1>
      <div class="studio-tools">
        <input id="studioFilterInput" type="search" placeholder="Filter studios by name..." value="${escapeHtml(studioFilter.text)}" oninput="handleStudioFilter(this.value)" />
        <label class="check-inline">
          <input type="checkbox" ${studioFilter.onlyWithData ? 'checked' : ''} onchange="toggleStudioData(this.checked)">
          Only studios with anime, staff or contracts
        </label>
      </div>
      <div class="studio-grid" id="studioGrid">${studioGridHtml()}</div>
    </section>
  `;
}

async function renderStudio() {
  try {
    const res = await apiFetch(`/api/studios/${selectedStudioId}`);
    const { studio, anime, staff, voice_actors } = res.data;

    return `
      <section class="container">
        <button class="secondary" onclick="navigate('studios')">← All Studios</button>

        <div class="panel" style="margin-top:20px;">
          <h1>${escapeHtml(studio.name)}</h1>
          <p class="muted" style="margin-top:6px;">Founded ${escapeHtml(studio.founded_year)} · ${anime.length} anime · ${staff.length} staff · ${voice_actors.filter(v => v.is_active).length} voice actors under contract</p>
        </div>

        <div class="panel">
          <h2>Anime by ${escapeHtml(studio.name)}</h2>
          ${anime.length
            ? `<div class="anime-grid" style="margin-top:15px;">${anime.map(animeCard).join('')}</div>`
            : '<p class="muted" style="margin-top:15px;">No anime from this studio yet.</p>'}
        </div>

        <div class="panel">
          <h2>Staff</h2>
          ${renderStaff(staff)}
        </div>

        <div class="panel">
          <h2>Voice Actors Under Contract</h2>
          ${voice_actors.length ? `
            <div class="table-wrapper" style="margin-top:15px;">
              <table>
                <thead><tr><th>Voice actor</th><th>Language</th><th>Contract</th><th>Status</th></tr></thead>
                <tbody>
                  ${voice_actors.map(v => `
                    <tr>
                      <td><div class="staff-card" style="padding:0;background:none;">${castAvatar(v.image_url, v.name)}<strong>${escapeHtml(v.name)}</strong></div></td>
                      <td>${escapeHtml(v.language)}</td>
                      <td>${escapeHtml(v.hire_date)} → ${escapeHtml(v.contract_expire_date)}</td>
                      <td>${v.is_active ? '<span class="active-badge">Active</span>' : '<span class="deleted-badge">Expired</span>'}</td>
                    </tr>
                  `).join('')}
                </tbody>
              </table>
            </div>
          ` : '<p class="muted" style="margin-top:15px;">No voice actors are under contract with this studio.</p>'}
        </div>
      </section>
    `;
  } catch (err) {
    return `<section class="container"><button class="secondary" onclick="navigate('studios')">← All Studios</button><div class="empty" style="margin-top:20px;">Failed to load this studio.</div></section>`;
  }
}

// ===================================================================
// SIGN UP + ADMIN ACCOUNT MANAGEMENT
// ===================================================================
// A box shown instead of the login / sign-up form when somebody is already logged in
function renderAlreadyLoggedIn() {
  return `
    <section class="container narrow">
      <div class="panel">
        <h2>You are already logged in</h2>
        <p class="muted" style="margin:8px 0 18px;">You are using the account <strong>${escapeHtml(currentAccount.username)}</strong> (${escapeHtml(currentAccount.account_type)}).</p>
        <button class="primary" onclick="navigate('home')">Go to the catalog</button>
        <button class="secondary" onclick="handleLogout()">Log out</button>
      </div>
    </section>
  `;
}

// "Show password" checkbox: switches every password box on the page between dots and text
function togglePasswordVisibility(show) {
  document.querySelectorAll('input[data-password]').forEach(input => {
    input.type = show ? 'text' : 'password';
  });
}

function renderSignup() {
  if (currentAccount) return renderAlreadyLoggedIn();
  const today = new Date().toISOString().slice(0, 10);
  return `
    <section class="container narrow">
      <h1 class="page-title">Create your account</h1>
      <div class="panel">
        <form onsubmit="handleSignup(event)">
          <p class="required-note"><span class="req" aria-hidden="true">*</span> = required field</p>
          <div class="form-grid">
            <div class="form-group full">
              <label>Username <span class="req" aria-hidden="true">*</span></label>
              <input name="username" required minlength="3" maxlength="50" autocomplete="username" placeholder="3-50 letters, numbers, dot, dash or underscore" />
            </div>
            <div class="form-group full">
              <label>Email <span class="req" aria-hidden="true">*</span></label>
              <input name="email" type="email" required maxlength="150" autocomplete="email" />
            </div>
            <div class="form-group">
              <label>Password <span class="req" aria-hidden="true">*</span></label>
              <input name="password" type="password" data-password required minlength="8" maxlength="72" autocomplete="new-password" />
            </div>
            <div class="form-group">
              <label>Confirm password <span class="req" aria-hidden="true">*</span></label>
              <input name="confirm" type="password" data-password required minlength="8" maxlength="72" autocomplete="new-password" />
            </div>
            <div class="form-group full">
              <label>Birthday (optional)</label>
              <input name="birthday" type="date" max="${today}" />
            </div>
          </div>
          <p class="muted" style="margin-top:10px;font-size:0.85rem;">Password: at least 8 characters, with at least one letter and one number.</p>
          <label class="check-inline" style="margin-top:8px;"><input type="checkbox" onchange="togglePasswordVisibility(this.checked)"> Show passwords</label>
          <button class="primary" style="margin-top:20px;width:100%;">Sign Up</button>
        </form>
        <p class="muted" style="margin-top:15px;">Already have an account? <button type="button" class="link-button" onclick="navigate('login')">Log in</button></p>
        <p class="muted" style="margin-top:8px;font-size:0.85rem;">Admin and Developer accounts can only be created by an Admin (Accounts page). Passwords are stored as bcrypt hashes, never as plain text.</p>
      </div>
    </section>
  `;
}

async function handleSignup(event) {
  event.preventDefault();
  const form = event.target;
  const fd = new FormData(form);

  if (fd.get('password') !== fd.get('confirm')) {
    showToast('The two passwords do not match.');
    return;
  }

  const username = fd.get('username').trim();
  try {
    const res = await apiFetch('/api/account/register', {
      method: 'POST',
      body: JSON.stringify({
        username,
        email: fd.get('email').trim(),
        password: fd.get('password'),
        birthday: fd.get('birthday') || null,
        account_type: 'Viewer'
      })
    });

    if (res.data.logged_in) {          // the server logged the new account in straight away
      currentAccount = {
        account_id: res.data.account_id,
        username: res.data.username,
        email: res.data.email,
        account_type: res.data.account_type,
        account_status: res.data.account_status
      };
      await refreshData();
      showToast(`Welcome, ${username}! Your account is ready.`);
      navigate('home');
    } else {
      showLogin('Your account was created. Please log in.');
    }
  } catch (err) {
    showToast(err.message || 'Sign up failed');
  }
}

function toggleStaffFields(type) {
  const adminField = document.getElementById('adminLevelField');
  const devField = document.getElementById('devKeyField');
  if (adminField) adminField.hidden = type !== 'Admin';
  if (devField) devField.hidden = type !== 'Developer';
}

function renderAccounts() {
  if (!isActiveAdmin()) return restrictedPage('Admin', 'manage accounts');

  const rows = accounts.map(a => {
    const isSelf = a.account_id === currentAccount.account_id;
    const banned = a.account_status === 'Banned';
    let activity = '';
    if (a.account_type === 'Viewer') activity = `${Number(a.review_count || 0)} reviews · ${Number(a.bookmark_count || 0)} bookmarks`;
    else if (a.account_type === 'Admin') activity = `Admin level ${Number(a.admin_level || 1)}`;
    else activity = 'Developer';

    let action = '<span class="muted">—</span>';
    if (!isSelf) {
      action = banned
        ? `<button class="primary" onclick="setAccountStatus(${a.account_id}, 'Active')">Reactivate</button>`
        : `<button class="danger" onclick="setAccountStatus(${a.account_id}, 'Banned')">Ban</button>`;
    }

    return `
      <tr class="${banned ? 'banned-row' : ''}">
        <td>${a.account_id}</td>
        <td><strong>${escapeHtml(a.username)}</strong>${isSelf ? ' <span class="tag">You</span>' : ''}</td>
        <td>${escapeHtml(a.email)}</td>
        <td>${escapeHtml(a.account_type)}</td>
        <td>${banned ? '<span class="deleted-badge">Banned</span>' : '<span class="active-badge">Active</span>'}</td>
        <td class="muted">${activity}</td>
        <td>${action}</td>
      </tr>
    `;
  }).join('');

  return `
    <section class="container">
      <h1 class="page-title">Account Management</h1>

      <div class="panel">
        <h2>All Accounts</h2>
        <p class="muted" style="margin-top:4px;">A banned Viewer can no longer review or bookmark; a banned Admin can no longer add or edit anime. You cannot ban yourself.</p>
        <div class="table-wrapper" style="margin-top:15px;">
          <table>
            <thead><tr><th>ID</th><th>Username</th><th>Email</th><th>Role</th><th>Status</th><th>Activity</th><th>Action</th></tr></thead>
            <tbody>${rows}</tbody>
          </table>
        </div>
      </div>

      <div class="panel">
        <h2>Create Account</h2>
        <form onsubmit="handleCreateAccount(event)">
          <p class="required-note"><span class="req" aria-hidden="true">*</span> = required field</p>
          <div class="form-grid" style="margin-top:15px;">
            <div class="form-group">
              <label>Account type</label>
              <select name="account_type" onchange="toggleStaffFields(this.value)">
                <option value="Viewer">Viewer</option>
                <option value="Admin">Admin</option>
                <option value="Developer">Developer</option>
              </select>
            </div>
            <div class="form-group">
              <label>Username <span class="req" aria-hidden="true">*</span></label>
              <input name="username" required minlength="3" maxlength="50" autocomplete="off" />
            </div>
            <div class="form-group">
              <label>Email <span class="req" aria-hidden="true">*</span></label>
              <input name="email" type="email" required maxlength="150" autocomplete="off" />
            </div>
            <div class="form-group">
              <label>Password (min. 8 characters) <span class="req" aria-hidden="true">*</span></label>
              <input name="password" type="password" required minlength="8" maxlength="72" autocomplete="new-password" />
            </div>
            <div class="form-group" id="adminLevelField" hidden>
              <label>Admin level</label>
              <input name="admin_level" type="number" min="1" max="99" value="1" />
            </div>
            <div class="form-group" id="devKeyField" hidden>
              <label>Developer key</label>
              <input name="dev_key" maxlength="100" placeholder="e.g. DEV-KEY-0002" />
            </div>
          </div>
          <button class="primary" style="margin-top:20px;">Create Account</button>
        </form>
      </div>
    </section>
  `;
}

async function setAccountStatus(accountId, status) {
  if (!isActiveAdmin()) return;
  const target = accounts.find(a => a.account_id === accountId);
  const name = target ? target.username : 'this account';
  const question = status === 'Banned'
    ? `Ban ${name}? They will no longer be able to review, bookmark or edit.`
    : `Reactivate ${name}?`;
  if (!confirm(question)) return;

  try {
    await apiFetch(`/api/account/${accountId}/status`, {
      method: 'PUT',
      body: JSON.stringify({ status })
    });
    showToast(status === 'Banned' ? `${name} was banned` : `${name} was reactivated`);
    await render();        // the Accounts page reloads the list itself
  } catch (err) {
    showToast(err.message || 'Failed to change account status');
  }
}

async function handleCreateAccount(event) {
  event.preventDefault();
  if (!isActiveAdmin()) { showToast('Only an active Admin can create accounts.'); return; }
  const form = event.target;
  const fd = new FormData(form);
  const type = fd.get('account_type');

  const payload = {
    username: fd.get('username').trim(),
    email: fd.get('email').trim(),
    password: fd.get('password'),
    account_type: type,
    admin_level: type === 'Admin' ? Number(fd.get('admin_level') || 1) : null,
    dev_key: type === 'Developer' ? (fd.get('dev_key') || '').trim() : null
  };

  try {
    await apiFetch('/api/account/register', { method: 'POST', body: JSON.stringify(payload) });
    showToast(`${type} account "${payload.username}" created`);
    await render();
  } catch (err) {
    showToast(err.message || 'Failed to create account');
  }
}

// ===================================================================
// DEVELOPER "SYSTEM" PAGE (read-only look at the database)
// ===================================================================
async function renderSystem() {
  if (!(accountRole() === 'Developer' && isActiveAccount())) return restrictedPage('Developer', 'open the System page');

  let data;
  try {
    const res = await apiFetch('/api/system/overview');
    data = res.data;
  } catch (err) {
    return `<section class="container"><div class="empty">Failed to load the system overview.</div></section>`;
  }

  const maxRows = Math.max(1, ...data.tables.map(t => Number(t.row_count)));
  const totalRows = data.tables.reduce((sum, t) => sum + Number(t.row_count), 0);

  return `
    <section class="container">
      <div class="section-heading">
        <h1 class="page-title">System Overview</h1>
        <button class="secondary" onclick="render()">↻ Refresh</button>
      </div>
      <p class="muted" style="margin:-10px 0 20px;">Database <strong>${escapeHtml(data.database.db_name)}</strong> · MySQL ${escapeHtml(data.database.version)} · read-only</p>

      <div class="stat-grid">
        <div class="stat-card"><strong>${data.tables.length}</strong>tables</div>
        <div class="stat-card"><strong>${totalRows}</strong>rows in total</div>
        <div class="stat-card"><strong>${data.triggers.length}</strong>triggers</div>
        <div class="stat-card"><strong>${data.procedures.length}</strong>stored procedures</div>
        <div class="stat-card"><strong>${data.views.length}</strong>views</div>
      </div>

      <div class="panel">
        <h2>Rows per table</h2>
        <div class="table-wrapper" style="margin-top:15px;">
          <table>
            <thead><tr><th>Table</th><th>Rows</th><th></th></tr></thead>
            <tbody>
              ${data.tables.map(t => `
                <tr>
                  <td><strong>${escapeHtml(t.table_name)}</strong></td>
                  <td>${Number(t.row_count)}</td>
                  <td><div class="bar"><span style="width:${Math.max(2, Math.round(Number(t.row_count) / maxRows * 100))}%"></span></div></td>
                </tr>
              `).join('')}
            </tbody>
          </table>
        </div>
      </div>

      <div class="panel">
        <h2>Triggers</h2>
        <div class="table-wrapper" style="margin-top:15px;">
          <table>
            <thead><tr><th>Name</th><th>Fires</th><th>Table</th></tr></thead>
            <tbody>
              ${data.triggers.map(t => `
                <tr><td><strong>${escapeHtml(t.name)}</strong></td><td>${escapeHtml(t.timing)} ${escapeHtml(t.event)}</td><td>${escapeHtml(t.table_name)}</td></tr>
              `).join('')}
            </tbody>
          </table>
        </div>
      </div>

      <div class="panel">
        <h2>Stored procedures</h2>
        <div class="tag-list">${data.procedures.map(p => `<span class="tag">${escapeHtml(p.name)}</span>`).join('')}</div>
        <h2 style="margin-top:25px;">Views</h2>
        <div class="tag-list">${data.views.map(v => `<span class="tag">${escapeHtml(v.name)}</span>`).join('')}</div>
      </div>
    </section>
  `;
}

// ===================================================================
// PROFILE + PAGE ROUTER
// ===================================================================
// ===================================================================
// LOGIN / LOGOUT
// ===================================================================
function setLoginError(message) {
  const box = document.getElementById('loginError');
  if (!box) return;
  box.textContent = message || '';
  box.hidden = !message;
}

function fillDemoAccount(username) {
  const user = document.getElementById('loginUser');
  const pass = document.getElementById('loginPass');
  if (user) user.value = username;
  if (pass) pass.value = DEMO_PASSWORD;
  setLoginError('');
}

function renderLogin() {
  if (currentAccount) return renderAlreadyLoggedIn();

  return `
    <section class="container narrow">
      <h1 class="page-title">Log in</h1>
      <div class="panel">
        ${loginNotice ? `<div class="auth-notice">${escapeHtml(loginNotice)}</div>` : ''}

        <form onsubmit="handleLogin(event)">
          <p class="required-note"><span class="req" aria-hidden="true">*</span> = required field</p>
          <div class="form-grid">
            <div class="form-group full">
              <label for="loginUser">Username or email <span class="req" aria-hidden="true">*</span></label>
              <input id="loginUser" name="username" required maxlength="150" autocomplete="username" />
            </div>
            <div class="form-group full">
              <label for="loginPass">Password <span class="req" aria-hidden="true">*</span></label>
              <input id="loginPass" name="password" type="password" data-password required maxlength="128" autocomplete="current-password" />
            </div>
          </div>

          <div class="auth-options">
            <label class="check-inline"><input type="checkbox" onchange="togglePasswordVisibility(this.checked)"> Show password</label>
            <label class="check-inline"><input type="checkbox" name="remember"> Remember me for 30 days</label>
          </div>

          <div class="auth-error" id="loginError" role="alert" hidden></div>
          <button class="primary" id="loginBtn" style="margin-top:20px;width:100%;">Log in</button>
        </form>

        <p class="muted" style="margin-top:15px;">New here? <button type="button" class="link-button" onclick="navigate('signup')">Create an account</button></p>

        ${SHOW_DEMO_HINTS ? `
          <details class="demo-hint">
            <summary>Demo accounts</summary>
            <p style="margin-top:8px;">Every demo account uses the password <code>${escapeHtml(DEMO_PASSWORD)}</code>. Click one to fill in the form.</p>
            <div class="demo-accounts">
              ${DEMO_ACCOUNTS.map(a => `<button type="button" onclick="fillDemoAccount('${a.username}')">${a.username} <span class="muted">· ${a.role}</span></button>`).join('')}
            </div>
          </details>
        ` : ''}
      </div>
    </section>
  `;
}

async function handleLogin(event) {
  event.preventDefault();
  const form = event.target;
  const fd = new FormData(form);
  const button = document.getElementById('loginBtn');

  setLoginError('');
  if (button) { button.disabled = true; button.textContent = 'Logging in...'; }

  try {
    const res = await apiFetch('/api/auth/login', {
      method: 'POST',
      body: JSON.stringify({
        username: String(fd.get('username') || '').trim(),
        password: fd.get('password'),
        remember: !!fd.get('remember')
      })
    });

    currentAccount = res.data;
    loginNotice = '';
    await refreshData();
    showToast(`Welcome back, ${currentAccount.username}!`);

    // go where the visitor wanted to go before being asked to log in
    const target = pendingPage || { page: 'home', id: null };
    pendingPage = null;
    const page = (target.page === 'login' || target.page === 'signup') ? 'home' : target.page;
    navigate(page, target.id);
  } catch (err) {
    setLoginError(err.message || 'Login failed. Please try again.');
    if (button) { button.disabled = false; button.textContent = 'Log in'; }
    const pass = document.getElementById('loginPass');
    if (pass) { pass.value = ''; pass.focus(); }
  }
}

// Clears everything that belonged to the account, then shows the public home page
async function finishLogout(message) {
  currentAccount = null;
  bookmarkList = [];
  adminAnimeList = [];
  accounts = [];
  editingAnimeId = null;
  pendingPage = null;
  await refreshData();
  showToast(message);
  navigate('home');
}

async function handleLogout() {
  try {
    await apiFetch('/api/auth/logout', { method: 'POST', body: JSON.stringify({}) });
  } catch (err) { /* even if the server cannot be reached, forget the account on this page */ }
  await finishLogout('You are logged out.');
}

async function handleLogoutEverywhere() {
  if (!confirm('Log out on ALL devices, including this one?')) return;
  try {
    await apiFetch('/api/auth/logout-all', { method: 'POST', body: JSON.stringify({}) });
    await finishLogout('You were logged out on all devices.');
  } catch (err) {
    showToast(err.message || 'Could not log out of all devices');
  }
}

// ===================================================================
// PROFILE (details + password)
// ===================================================================
async function renderAccount() {
  if (!currentAccount) return '';

  let details = {};
  try {
    const res = await apiFetch(`/api/account/${currentAccount.account_id}`);
    details = res.data || {};
  } catch (e) { /* show what we already know */ }

  // Viewers can pick a favorite genre and a favorite anime (saved in the Viewer table)
  const isViewer = currentAccount.account_type === 'Viewer';
  let genreChoices = [];
  let animeChoices = [];
  if (isViewer) {
    try { genreChoices = await apiFetch('/api/genres'); } catch (e) { genreChoices = []; }
    try { animeChoices = (await apiFetch('/api/anime')).data || []; } catch (e) { animeChoices = []; }
    animeChoices = [...animeChoices].sort((a, b) => String(a.title).localeCompare(String(b.title)));
    // if the saved favorite was removed from the site later, keep it in the list so it is not lost silently
    if (details.favorite_anime_id && !animeChoices.some((a) => a.anime_id === details.favorite_anime_id)) {
      animeChoices.push({ anime_id: details.favorite_anime_id, title: `${details.favorite_anime} (no longer listed)` });
    }
  }
  const favoritesLine = isViewer
    ? `<p class="muted">Favorite genre: <strong>${escapeHtml(details.favorite_genre || 'not set')}</strong> · Favorite anime: <strong>${escapeHtml(details.favorite_anime || 'not set')}</strong></p>`
    : '';

  let sessionEnd = 'unknown';
  if (currentAccount.session_expires_at) {
    const when = new Date(String(currentAccount.session_expires_at).replace(' ', 'T'));
    if (!Number.isNaN(when.getTime())) sessionEnd = when.toLocaleString();
  }
  const today = new Date().toISOString().slice(0, 10);

  return `
    <section class="container">
      <h1 class="page-title">Account Profile</h1>

      <div class="panel">
        <div class="profile">
          <div class="avatar">${escapeHtml(currentAccount.username.charAt(0).toUpperCase())}</div>
          <div>
            <h2>${escapeHtml(currentAccount.username)}</h2>
            <p class="muted">Role: ${escapeHtml(currentAccount.account_type)} · Status: <span class="active-badge">${escapeHtml(currentAccount.account_status)}</span></p>
            ${favoritesLine}
          </div>
        </div>

        <form onsubmit="handleProfileSave(event)">
          <p class="required-note"><span class="req" aria-hidden="true">*</span> = required field</p>
          <div class="form-grid">
            <div class="form-group">
              <label>Username</label>
              <input value="${escapeHtml(currentAccount.username)}" disabled />
            </div>
            <div class="form-group">
              <label>Account role</label>
              <input value="${escapeHtml(currentAccount.account_type)}" disabled />
            </div>
            <div class="form-group">
              <label>Email address <span class="req" aria-hidden="true">*</span></label>
              <input name="email" type="email" required maxlength="150" value="${escapeHtml(details.email || currentAccount.email)}" />
            </div>
            <div class="form-group">
              <label>Birthday</label>
              <input name="birthday" type="date" max="${today}" value="${escapeHtml(details.birthday || '')}" />
            </div>
            ${isViewer ? `
            <div class="form-group">
              <label>Favorite genre (optional)</label>
              <select name="favorite_genre_id">
                <option value="">None</option>
                ${genreChoices.map((g) => `<option value="${g.genre_id}"${g.genre_id === details.favorite_genre_id ? ' selected' : ''}>${escapeHtml(g.genre_name)}</option>`).join('')}
              </select>
            </div>
            <div class="form-group">
              <label>Favorite anime (optional)</label>
              <select name="favorite_anime_id">
                <option value="">None</option>
                ${animeChoices.map((a) => `<option value="${a.anime_id}"${a.anime_id === details.favorite_anime_id ? ' selected' : ''}>${escapeHtml(a.title)}</option>`).join('')}
              </select>
            </div>` : ''}
          </div>
          <button class="primary" style="margin-top:15px;">Save changes</button>
        </form>
      </div>

      <div class="panel">
        <h2>Security</h2>
        <p class="muted" style="margin:6px 0 18px;">You are logged in on this device until <strong>${escapeHtml(sessionEnd)}</strong>.</p>

        <form onsubmit="handleChangePassword(event)">
          <p class="required-note"><span class="req" aria-hidden="true">*</span> = required field</p>
          <h3 class="edit-subtitle" style="margin-top:0;">Change password</h3>
          <div class="form-grid">
            <div class="form-group full">
              <label>Current password <span class="req" aria-hidden="true">*</span></label>
              <input name="current_password" type="password" data-password required maxlength="128" autocomplete="current-password" />
            </div>
            <div class="form-group">
              <label>New password <span class="req" aria-hidden="true">*</span></label>
              <input name="new_password" type="password" data-password required minlength="8" maxlength="72" autocomplete="new-password" />
            </div>
            <div class="form-group">
              <label>Repeat new password <span class="req" aria-hidden="true">*</span></label>
              <input name="confirm" type="password" data-password required minlength="8" maxlength="72" autocomplete="new-password" />
            </div>
          </div>
          <p class="muted" style="margin-top:10px;font-size:0.85rem;">At least 8 characters, with a letter and a number. Changing it logs you out on all your other devices.</p>
          <div style="margin-top:8px;"><label class="check-inline"><input type="checkbox" onchange="togglePasswordVisibility(this.checked)"> Show passwords</label></div>
          <button class="primary" style="margin-top:15px;">Change password</button>
        </form>

        <div class="danger-zone">
          <h3 class="edit-subtitle" style="margin-top:0;">Log out everywhere</h3>
          <p class="muted" style="margin:4px 0 12px;">Lost a device or used a shared computer? End every login of this account at once.</p>
          <button class="danger" type="button" onclick="handleLogoutEverywhere()">Log out of all devices</button>
        </div>
      </div>
    </section>
  `;
}

async function handleProfileSave(event) {
  event.preventDefault();
  const fd = new FormData(event.target);
  const email = String(fd.get('email') || '').trim();
  const payload = { email, birthday: fd.get('birthday') || null };
  // the favorite fields only exist on the Viewer's form; an empty choice ("None") clears the favorite
  if (fd.has('favorite_genre_id')) payload.favorite_genre_id = fd.get('favorite_genre_id') || null;
  if (fd.has('favorite_anime_id')) payload.favorite_anime_id = fd.get('favorite_anime_id') || null;
  try {
    await apiFetch(`/api/account/${currentAccount.account_id}`, {
      method: 'PUT',
      body: JSON.stringify(payload)
    });
    currentAccount.email = email;
    showToast('Profile saved');
    await render();                 // refresh the page so the header shows the new favorites
  } catch (err) {
    showToast(err.message || 'Could not save your profile');
  }
}

async function handleChangePassword(event) {
  event.preventDefault();
  const form = event.target;
  const fd = new FormData(form);

  if (fd.get('new_password') !== fd.get('confirm')) {
    showToast('The two new passwords do not match.');
    return;
  }

  try {
    const res = await apiFetch('/api/auth/password', {
      method: 'PUT',
      body: JSON.stringify({
        current_password: fd.get('current_password'),
        new_password: fd.get('new_password')
      })
    });
    if (form.reset) form.reset();
    showToast(res.message || 'Password changed');
  } catch (err) {
    showToast(err.message || 'Could not change the password');
  }
}

// ===================================================================
// PAGE ROUTER
// ===================================================================
async function render() {
  const app = document.getElementById('app');
  if (!app) return;

  const token = ++renderToken;

  // A guest asked for a page that needs a login: show the login page instead
  // (and remember where they wanted to go, so we can take them there afterwards)
  if (!currentAccount && LOGIN_REQUIRED_PAGES[currentPage]) {
    pendingPage = { page: currentPage, id: selectedAnimeId };
    loginNotice = `Please log in to open ${LOGIN_REQUIRED_PAGES[currentPage]}.`;
    currentPage = 'login';
  }

  updateNav();
  updateUserChip();

  let html = '';
  let afterDraw = null;

  if (currentPage === 'home') {
    html = renderHome();
    afterDraw = () => {
      updateHomeResults();
      if (searchState.query) runSearch();
    };
  }
  else if (currentPage === 'manage') {
    await refreshAdminAnime();          // also notices straight away if the session has ended
    html = renderManage();
  }
  else if (currentPage === 'detail') html = await renderDetail();
  else if (currentPage === 'studios') html = await renderStudios();
  else if (currentPage === 'studio') html = await renderStudio();
  else if (currentPage === 'bookmarks') {
    await refreshBookmarks();           // fresh list (other devices may have changed it) + session check
    html = renderBookmarks();
  }
  else if (currentPage === 'accounts') {
    if (isActiveAdmin()) {
      try {
        await loadAccounts();
        html = renderAccounts();
      } catch (err) {
        html = `<section class="container"><div class="empty">Failed to load the accounts.</div></section>`;
      }
    } else {
      html = restrictedPage('Admin', 'manage accounts');
    }
  }
  else if (currentPage === 'system') html = await renderSystem();
  else if (currentPage === 'signup') html = renderSignup();
  else if (currentPage === 'login') {
    html = renderLogin();
    afterDraw = () => {
      const user = document.getElementById('loginUser');
      if (user && user.focus) user.focus();
    };
  }
  else if (currentPage === 'account') html = await renderAccount();

  if (token !== renderToken) return;     // a newer render started while this one was loading

  app.innerHTML = html;
  if (afterDraw) afterDraw();
}

window.addEventListener('DOMContentLoaded', initApp);
