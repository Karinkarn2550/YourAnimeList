# YourAnimeList

An anime catalogue website with a MySQL database behind it. Built for the **CSS326 Database Programming Laboratory** final project (Sirindhorn International Institute of Technology, Thammasat University), Section 8, Group 4.

Visitors can browse and search anime. Logged-in users get a role (**Viewer**, **Admin** or **Developer**) with different permissions, enforced on the server and again inside the database.

## Features

| Role | What they can do |
|---|---|
| Guest | Browse and search anime and studios, open anime detail pages |
| **Viewer** | Everything a guest can, plus: write, edit and delete reviews (rating 1-10), bookmark anime with a watch status, choose a favorite genre and favorite anime, change their own profile and password |
| **Admin** | Add anime (with genres and cast), edit anime, soft-delete and restore anime, create accounts, ban and reactivate accounts |
| **Developer** | Add, soft-delete and restore anime, open the read-only **System** page (table row counts, triggers, procedures, views) |

Other features: anime search by title, genre, studio, voice actor or character; poster and cast pictures; sessions with "log out of all devices".

## Tech stack

- **Database:** MySQL 8.0+
- **Backend:** Node.js, Express 4, `mysql2`, `bcrypt`, `dotenv`, `cors`
- **Frontend:** plain HTML, CSS and JavaScript (a single-page app in `public/`)

## Getting started

### 1. Requirements
- Node.js 18 or newer
- MySQL Server 8.0 or newer (and MySQL Workbench, or the `mysql` command line)

### 2. Install
```bash
git clone https://github.com/Karinkarn2550/YourAnimeList.git
cd YourAnimeList
npm install
```

### 3. Create the database
The SQL file creates the `animation_production` database, all tables, triggers, procedures, views and the sample data.

> **Warning:** the file starts with `DROP DATABASE IF EXISTS animation_production;`. Running it again erases everything in that database.

In MySQL Workbench: **File -> Run SQL Script...** and choose `animation_production_FinalSql.sql`.
Or from a terminal:
```bash
mysql -u root -p < animation_production_FinalSql.sql
```

### 4. Configure the database login
Copy `.env.example` to `.env` and fill in your own MySQL user and password:
```
DB_HOST=localhost
DB_PORT=3306
DB_USER=your_mysql_user
DB_PASSWORD=your_mysql_password
DB_NAME=animation_production
PORT=3000
COOKIE_SECURE=false
```
The server will not start without `DB_USER` and `DB_PASSWORD`. The `.env` file is listed in `.gitignore` and must never be committed. Set `COOKIE_SECURE=true` only when the site is served over HTTPS.

### 5. Run
```bash
npm start
```
Open **http://localhost:3000**. For auto-restart while editing code, use `npm run dev`.

## Demo accounts

The sample data contains these accounts (the demo password is given in the course submission and is not stored in this README):

| Username | Role |
|---|---|
| `john_doe`, `mika_sato` | Viewer |
| `demo_admin`, `admin_sarah` | Admin |
| `dev_alex` | Developer |

All passwords are stored as bcrypt hashes. To make a hash for a new account:
```bash
node make_password_hash.js "MyNewPassword1"
```

## Database

- **17 tables**, **21 foreign keys**, **8 triggers**, **18 stored procedures**, **3 views**
- `Account` is a supertype with three subtype tables: `Viewer`, `Admin`, `Developer`
- Many-to-many links are tables of their own: `Anime_Genre`, `Voice`, `Hire`, `Bookmark`, `Review`
- `UserSession` and `LoginAttempt` support secure login (sessions and brute-force protection)
- Example procedure: `AddAnime` inserts an anime, its genres and its cast in **one transaction** and rolls everything back if any step fails
- Example trigger: `EndSessionsWhenAccountBanned` deletes a user's sessions as soon as the account is banned
- Anime are **soft-deleted** (`is_deleted = 1`) so reviews and bookmarks are kept and the anime can be restored

## Security

- Passwords hashed with **bcrypt** (cost 10); never stored or returned as plain text
- Login sessions use a random token in an **HttpOnly** cookie; only the **SHA-256 hash** of the token is stored in the database
- Login throttling: 5 wrong tries for one username, or 20 from one IP address, within 15 minutes locks the login for a while
- Every query uses `?` **placeholders** (no SQL built from user input); `multipleStatements` is off
- Database credentials come only from `.env`
- Error messages sent to the browser are short and generic; the details stay in the server log
- Roles are checked on the server (`requireRole` in `lib/auth.js`), and database triggers and procedures check them again
- State-changing requests are checked against the site's own origin

## Project structure

```
app.js                      Express server setup, global error handler
db.js                       MySQL connection pool (reads .env)
animation_production_FinalSql.sql   Database: tables, triggers, procedures, views, sample data
make_password_hash.js       Creates a bcrypt hash for a password
fetch_posters.js            Optional helper: fills poster URLs (dry run by default)
fetch_characters.js         Optional helper: fills character picture URLs
fetch_voiceactors.js        Optional helper: fills voice actor picture URLs
lib/
  auth.js                   Sessions, requireRole, origin check
  animeSql.js               Shared SQL column lists
controllers/                Request handling: anime, account, auth, bookmarks,
                            reviews, studios, genres, system
routes/                     URL to controller mapping and role rules
public/
  index.html                Page shell
  css/style.css             Styling
  js/app.js                 Single-page front end (all pages)
.env.example                Template for your .env
```

## API overview

| Path | Purpose |
|---|---|
| `/api/auth` | Login, logout, current user, change password |
| `/api/account` | Sign-up, profile (including favorites), account management |
| `/api/anime` | List, search, read, create, edit, soft-delete, restore |
| `/api/genres`, `/api/studios` | Lists used by the pages and forms |
| `/api/reviews` | Create, update and delete the signed-in Viewer's review |
| `/api/bookmarks` | List, toggle and change watch status |
| `/api/system` | Developer-only overview of the database |

## Helper scripts (optional)

`fetch_posters.js`, `fetch_characters.js` and `fetch_voiceactors.js` fill in picture URLs from free public APIs (Jikan, AniList). By default each one does a **dry run** and writes a preview `.sql` file; add `--apply` to update your database. They read the same `.env` as the app.

## Notes

This is a university coursework project. Poster and cast images are linked from external websites and belong to their respective owners.
