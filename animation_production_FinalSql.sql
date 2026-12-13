-- ============================================================
-- Animation Production and Management Database
-- MySQL 8.0+
-- ============================================================

DROP DATABASE IF EXISTS animation_production;

CREATE DATABASE animation_production
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;

USE animation_production;

-- ============================================================
-- 1. REFERENCE AND ACCOUNT TABLES
-- ============================================================

CREATE TABLE Account (
    account_id       INT UNSIGNED NOT NULL AUTO_INCREMENT,
    username         VARCHAR(50)  NOT NULL,
    password_hash    VARCHAR(255) NOT NULL,
    email            VARCHAR(150) NOT NULL,
    account_type     ENUM('Viewer', 'Admin', 'Developer') NOT NULL,
    account_status   ENUM('Active', 'Banned') NOT NULL DEFAULT 'Active',
    birthday         DATE NULL,

    PRIMARY KEY (account_id),
    CONSTRAINT uq_account_username UNIQUE (username),
    CONSTRAINT uq_account_email UNIQUE (email),
    CONSTRAINT chk_account_username_nonempty CHECK (CHAR_LENGTH(TRIM(username)) > 0),
    CONSTRAINT chk_account_email_nonempty CHECK (CHAR_LENGTH(TRIM(email)) > 0)
) ENGINE = InnoDB;

CREATE TABLE Genre (
    genre_id     INT UNSIGNED NOT NULL AUTO_INCREMENT,
    genre_name   VARCHAR(30) NOT NULL,

    PRIMARY KEY (genre_id),
    CONSTRAINT uq_genre_name UNIQUE (genre_name),
    CONSTRAINT chk_genre_name_nonempty CHECK (CHAR_LENGTH(TRIM(genre_name)) > 0)
) ENGINE = InnoDB;

CREATE TABLE Studio (
    studio_id     INT UNSIGNED NOT NULL AUTO_INCREMENT,
    name          VARCHAR(150) NOT NULL,
    founded_year  INT NOT NULL,

    PRIMARY KEY (studio_id),
    CONSTRAINT uq_studio_name UNIQUE (name),
    CONSTRAINT chk_studio_name_nonempty CHECK (CHAR_LENGTH(TRIM(name)) > 0),
    CONSTRAINT chk_studio_founded_year CHECK (founded_year BETWEEN 1920 AND 2100)
) ENGINE = InnoDB;

-- ============================================================
-- 2. ACCOUNT SUBTYPE TABLES
-- ============================================================

CREATE TABLE Viewer (
    viewer_id          INT UNSIGNED NOT NULL,
    favorite_genre_id  INT UNSIGNED NULL,
    favorite_anime_id  INT UNSIGNED NULL,

    PRIMARY KEY (viewer_id),
    CONSTRAINT fk_viewer_account
        FOREIGN KEY (viewer_id) REFERENCES Account (account_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_viewer_favorite_genre
        FOREIGN KEY (favorite_genre_id) REFERENCES Genre (genre_id)
        ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE = InnoDB;

CREATE TABLE Admin (
    admin_id     INT UNSIGNED NOT NULL,
    admin_level  INT UNSIGNED NOT NULL DEFAULT 1,

    PRIMARY KEY (admin_id),
    CONSTRAINT fk_admin_account
        FOREIGN KEY (admin_id) REFERENCES Account (account_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT chk_admin_level CHECK (admin_level >= 1)
) ENGINE = InnoDB;

CREATE TABLE Developer (
    developer_id  INT UNSIGNED NOT NULL,
    dev_key       VARCHAR(100) NOT NULL,

    PRIMARY KEY (developer_id),
    CONSTRAINT uq_developer_dev_key UNIQUE (dev_key),
    CONSTRAINT fk_developer_account
        FOREIGN KEY (developer_id) REFERENCES Account (account_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT chk_developer_key_nonempty CHECK (CHAR_LENGTH(TRIM(dev_key)) > 0)
) ENGINE = InnoDB;

-- ============================================================
-- 3. ANIME TABLE
-- ============================================================

CREATE TABLE Anime (
    anime_id       INT UNSIGNED NOT NULL AUTO_INCREMENT,
    title          VARCHAR(150) NOT NULL,
    release_type   VARCHAR(30) NOT NULL,
    release_year   INT NOT NULL,
    synopsis       TEXT NULL,
    poster_url     VARCHAR(500) NULL,
    is_deleted     BOOLEAN NOT NULL DEFAULT FALSE,
    studio_id      INT UNSIGNED NOT NULL,
    admin_id       INT UNSIGNED NULL,

    PRIMARY KEY (anime_id),
    CONSTRAINT uq_anime_title UNIQUE (title),
    CONSTRAINT fk_anime_studio
        FOREIGN KEY (studio_id) REFERENCES Studio (studio_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_anime_admin
        FOREIGN KEY (admin_id) REFERENCES Admin (admin_id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT chk_anime_title_nonempty CHECK (CHAR_LENGTH(TRIM(title)) > 0),
    CONSTRAINT chk_anime_release_type CHECK (release_type IN ('TV', 'Movie', 'OVA', 'ONA', 'Special')),
    CONSTRAINT chk_anime_release_year CHECK (release_year BETWEEN 1900 AND 2100),
    CONSTRAINT chk_anime_poster_url CHECK (poster_url IS NULL OR CHAR_LENGTH(TRIM(poster_url)) > 0),

    INDEX idx_anime_studio (studio_id),
    INDEX idx_anime_release_type (release_type),
    INDEX idx_anime_release_year (release_year),
    INDEX idx_anime_is_deleted (is_deleted)
) ENGINE = InnoDB;

ALTER TABLE Viewer
    ADD CONSTRAINT fk_viewer_favorite_anime
        FOREIGN KEY (favorite_anime_id) REFERENCES Anime (anime_id)
        ON UPDATE CASCADE ON DELETE SET NULL;

-- ============================================================
-- 4. STAFF, CHARACTERS, AND VOICE ACTORS
-- ============================================================

CREATE TABLE Staff (
    staff_id    INT UNSIGNED NOT NULL AUTO_INCREMENT,
    name        VARCHAR(150) NOT NULL,
    role        VARCHAR(50) NOT NULL,
    email       VARCHAR(150) NOT NULL,
    studio_id   INT UNSIGNED NOT NULL,

    PRIMARY KEY (staff_id),
    CONSTRAINT uq_staff_email UNIQUE (email),
    CONSTRAINT fk_staff_studio
        FOREIGN KEY (studio_id) REFERENCES Studio (studio_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_staff_name_nonempty CHECK (CHAR_LENGTH(TRIM(name)) > 0),
    CONSTRAINT chk_staff_role_nonempty CHECK (CHAR_LENGTH(TRIM(role)) > 0),
    CONSTRAINT chk_staff_email_nonempty CHECK (CHAR_LENGTH(TRIM(email)) > 0),
    INDEX idx_staff_studio (studio_id)
) ENGINE = InnoDB;

CREATE TABLE `Character` (
    character_id  INT UNSIGNED NOT NULL AUTO_INCREMENT,
    name          VARCHAR(150) NOT NULL,
    role_type     VARCHAR(100) NOT NULL,
    image_url     VARCHAR(500) NULL,
    anime_id      INT UNSIGNED NOT NULL,

    PRIMARY KEY (character_id),
    CONSTRAINT fk_character_anime
        FOREIGN KEY (anime_id) REFERENCES Anime (anime_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT chk_character_name_nonempty CHECK (CHAR_LENGTH(TRIM(name)) > 0),
    CONSTRAINT chk_character_role_nonempty CHECK (CHAR_LENGTH(TRIM(role_type)) > 0),
    CONSTRAINT chk_character_image_url CHECK (image_url IS NULL OR CHAR_LENGTH(TRIM(image_url)) > 0),
    INDEX idx_character_anime (anime_id)
) ENGINE = InnoDB;

CREATE TABLE Voice_Actor (
    voice_actor_id  INT UNSIGNED NOT NULL AUTO_INCREMENT,
    name            VARCHAR(150) NOT NULL,
    language        VARCHAR(50) NOT NULL,
    agency          VARCHAR(150) NOT NULL,
    image_url       VARCHAR(500) NULL,

    PRIMARY KEY (voice_actor_id),
    CONSTRAINT chk_voice_actor_name_nonempty CHECK (CHAR_LENGTH(TRIM(name)) > 0),
    CONSTRAINT chk_voice_actor_language_nonempty CHECK (CHAR_LENGTH(TRIM(language)) > 0),
    CONSTRAINT chk_voice_actor_agency_nonempty CHECK (CHAR_LENGTH(TRIM(agency)) > 0),
    CONSTRAINT chk_voice_actor_image_url CHECK (image_url IS NULL OR CHAR_LENGTH(TRIM(image_url)) > 0)
) ENGINE = InnoDB;

-- ============================================================
-- 5. ASSOCIATIVE TABLES
-- ============================================================

CREATE TABLE Hire (
    studio_id             INT UNSIGNED NOT NULL,
    voice_actor_id        INT UNSIGNED NOT NULL,
    hire_date             DATE NOT NULL,
    contract_expire_date  DATE NOT NULL,
    salary                DECIMAL(10,2) NULL,

    PRIMARY KEY (studio_id, voice_actor_id),
    CONSTRAINT fk_hire_studio
        FOREIGN KEY (studio_id) REFERENCES Studio (studio_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_hire_voice_actor
        FOREIGN KEY (voice_actor_id) REFERENCES Voice_Actor (voice_actor_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT chk_hire_contract_dates CHECK (contract_expire_date >= hire_date),
    CONSTRAINT chk_hire_salary CHECK (salary IS NULL OR salary >= 0),
    INDEX idx_hire_voice_actor (voice_actor_id)
) ENGINE = InnoDB;

CREATE TABLE Voice (
    voice_actor_id    INT UNSIGNED NOT NULL,
    character_id      INT UNSIGNED NOT NULL,
    role_priority     VARCHAR(20) NOT NULL,
    recording_studio  VARCHAR(100) NULL,

    PRIMARY KEY (voice_actor_id, character_id),
    CONSTRAINT fk_voice_voice_actor
        FOREIGN KEY (voice_actor_id) REFERENCES Voice_Actor (voice_actor_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_voice_character
        FOREIGN KEY (character_id) REFERENCES `Character` (character_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT chk_voice_role_priority CHECK (role_priority IN ('Main', 'Supporting', 'Guest')),
    INDEX idx_voice_character (character_id)
) ENGINE = InnoDB;

CREATE TABLE Anime_Genre (
    anime_id  INT UNSIGNED NOT NULL,
    genre_id  INT UNSIGNED NOT NULL,

    PRIMARY KEY (anime_id, genre_id),
    CONSTRAINT fk_anime_genre_anime
        FOREIGN KEY (anime_id) REFERENCES Anime (anime_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_anime_genre_genre
        FOREIGN KEY (genre_id) REFERENCES Genre (genre_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    INDEX idx_anime_genre_genre (genre_id)
) ENGINE = InnoDB;

CREATE TABLE Bookmark (
    viewer_id     INT UNSIGNED NOT NULL,
    anime_id      INT UNSIGNED NOT NULL,
    watch_status  ENUM('Watching', 'Completed', 'Plan to watch') NOT NULL DEFAULT 'Plan to watch',
    date_added    DATE NOT NULL DEFAULT (CURRENT_DATE),

    PRIMARY KEY (viewer_id, anime_id),
    CONSTRAINT fk_bookmark_viewer
        FOREIGN KEY (viewer_id) REFERENCES Viewer (viewer_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_bookmark_anime
        FOREIGN KEY (anime_id) REFERENCES Anime (anime_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    INDEX idx_bookmark_anime (anime_id),
    INDEX idx_bookmark_status (watch_status)
) ENGINE = InnoDB;

CREATE TABLE Review (
    viewer_id     INT UNSIGNED NOT NULL,
    anime_id      INT UNSIGNED NOT NULL,
    rating_score  TINYINT UNSIGNED NOT NULL,
    review_text   TEXT NULL,
    created_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    PRIMARY KEY (viewer_id, anime_id),
    CONSTRAINT fk_review_viewer
        FOREIGN KEY (viewer_id) REFERENCES Viewer (viewer_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_review_anime
        FOREIGN KEY (anime_id) REFERENCES Anime (anime_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT chk_review_rating CHECK (rating_score BETWEEN 1 AND 10),
    INDEX idx_review_anime (anime_id)
) ENGINE = InnoDB;

-- ============================================================
-- 5b. AUTHENTICATION: LOGIN SESSIONS AND LOGIN ATTEMPTS
-- ============================================================

-- One row per logged-in browser. The browser keeps a random token in an HttpOnly
-- cookie; only the SHA-256 HASH of that token is stored here, so a leaked copy of
-- this table cannot be used to log in. Deleting a row = logging that browser out.
CREATE TABLE UserSession (
    token_hash    CHAR(64)     NOT NULL,
    account_id    INT UNSIGNED NOT NULL,
    created_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    expires_at    DATETIME     NOT NULL,
    last_seen_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    ip_address    VARCHAR(45)  NULL,
    user_agent    VARCHAR(255) NULL,

    PRIMARY KEY (token_hash),
    INDEX idx_session_account (account_id),
    INDEX idx_session_expires (expires_at),
    CONSTRAINT fk_session_account
        FOREIGN KEY (account_id) REFERENCES Account (account_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT chk_session_hash_length CHECK (CHAR_LENGTH(token_hash) = 64),
    CONSTRAINT chk_session_expiry CHECK (expires_at > created_at)
) ENGINE = InnoDB;

-- Every login try (good or bad). Used to slow down password guessing:
-- 5 wrong tries for one username (or 20 from one IP address) within 15 minutes = locked for a while.
CREATE TABLE LoginAttempt (
    attempt_id      BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    identifier      VARCHAR(150) NOT NULL,        -- what was typed (username or e-mail, lower-case)
    account_id      INT UNSIGNED NULL,            -- filled when the identifier matched an account
    was_successful  BOOLEAN      NOT NULL,
    ip_address      VARCHAR(45)  NULL,
    attempted_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (attempt_id),
    INDEX idx_attempt_identifier (identifier, attempted_at),
    INDEX idx_attempt_ip (ip_address, attempted_at),
    CONSTRAINT fk_attempt_account
        FOREIGN KEY (account_id) REFERENCES Account (account_id)
        ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE = InnoDB;

-- ============================================================
-- 6. TRIGGERS
-- ============================================================

DELIMITER $$

CREATE TRIGGER ValidateReviewRatingBeforeInsert
BEFORE INSERT ON Review
FOR EACH ROW
BEGIN
    IF NEW.rating_score < 1 OR NEW.rating_score > 10 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Review rating must be between 1 and 10.';
    END IF;
    IF NOT EXISTS (
        SELECT 1 FROM Account a
        WHERE a.account_id = NEW.viewer_id AND a.account_type = 'Viewer' AND a.account_status = 'Active'
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only an active Viewer account can submit a review.';
    END IF;
    IF NOT EXISTS (
        SELECT 1 FROM Anime an WHERE an.anime_id = NEW.anime_id AND an.is_deleted = FALSE
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cannot review a deleted or non-existent anime.';
    END IF;
END$$

CREATE TRIGGER ValidateReviewRatingBeforeUpdate
BEFORE UPDATE ON Review
FOR EACH ROW
BEGIN
    IF NEW.rating_score < 1 OR NEW.rating_score > 10 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Review rating must be between 1 and 10.';
    END IF;
    IF NOT EXISTS (
        SELECT 1 FROM Account a
        WHERE a.account_id = NEW.viewer_id AND a.account_type = 'Viewer' AND a.account_status = 'Active'
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only an active Viewer account can update a review.';
    END IF;
    IF NOT EXISTS (
        SELECT 1 FROM Anime an WHERE an.anime_id = NEW.anime_id AND an.is_deleted = FALSE
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cannot update review for a deleted anime.';
    END IF;
END$$

CREATE TRIGGER ValidateViewerSubtypeInsert
BEFORE INSERT ON Viewer
FOR EACH ROW
BEGIN
    IF NOT EXISTS (SELECT 1 FROM Account WHERE account_id = NEW.viewer_id AND account_type = 'Viewer') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Viewer row requires Account with account_type Viewer.';
    END IF;
END$$

CREATE TRIGGER ValidateAdminSubtypeInsert
BEFORE INSERT ON Admin
FOR EACH ROW
BEGIN
    IF NOT EXISTS (SELECT 1 FROM Account WHERE account_id = NEW.admin_id AND account_type = 'Admin') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Admin row requires Account with account_type Admin.';
    END IF;
END$$

CREATE TRIGGER ValidateDeveloperSubtypeInsert
BEFORE INSERT ON Developer
FOR EACH ROW
BEGIN
    IF NOT EXISTS (SELECT 1 FROM Account WHERE account_id = NEW.developer_id AND account_type = 'Developer') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Developer row requires Account with account_type Developer.';
    END IF;
END$$

CREATE TRIGGER PreventAccountRoleChange
BEFORE UPDATE ON Account
FOR EACH ROW
BEGIN
    IF NEW.account_type <> OLD.account_type THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Account role cannot be changed after account creation.';
    END IF;
END$$

CREATE TRIGGER ValidateBookmarkBeforeInsert
BEFORE INSERT ON Bookmark
FOR EACH ROW
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM Account a
        WHERE a.account_id = NEW.viewer_id AND a.account_type = 'Viewer' AND a.account_status = 'Active'
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only active Viewers can create bookmarks.';
    END IF;
    IF NOT EXISTS (
        SELECT 1 FROM Anime an WHERE an.anime_id = NEW.anime_id AND an.is_deleted = FALSE
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cannot bookmark a deleted or non-existent anime.';
    END IF;
END$$

DELIMITER ;

-- ============================================================
-- 7. STORED PROCEDURES
-- ============================================================


DROP PROCEDURE IF EXISTS CreateAccount;
DELIMITER $$
CREATE PROCEDURE CreateAccount (
    IN p_username       VARCHAR(50),
    IN p_password_hash  VARCHAR(255),
    IN p_email          VARCHAR(150),
    IN p_account_type   VARCHAR(20),
    IN p_birthday       DATE,
    IN p_admin_level    INT UNSIGNED,
    IN p_dev_key        VARCHAR(100)
)
BEGIN
    DECLARE v_account_id INT UNSIGNED;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    IF p_account_type NOT IN ('Viewer', 'Admin', 'Developer') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid account type.';
    END IF;

    START TRANSACTION;

    INSERT INTO Account (username, password_hash, email, account_type, birthday)
    VALUES (p_username, p_password_hash, p_email, p_account_type, p_birthday);

    SET v_account_id = LAST_INSERT_ID();

    IF p_account_type = 'Viewer' THEN
        INSERT INTO Viewer (viewer_id) VALUES (v_account_id);
    ELSEIF p_account_type = 'Admin' THEN
        INSERT INTO Admin (admin_id, admin_level) VALUES (v_account_id, COALESCE(p_admin_level, 1));
    ELSE
        IF p_dev_key IS NULL OR CHAR_LENGTH(TRIM(p_dev_key)) = 0 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Developer account requires dev_key.';
        END IF;
        INSERT INTO Developer (developer_id, dev_key) VALUES (v_account_id, p_dev_key);
    END IF;

    COMMIT;
    SELECT v_account_id AS account_id;
END$$
DELIMITER ;


-- ------------------------------------------------------------
-- AddCastToAnime  (internal helper, used by AddAnime and UpdateAnime)
-- Adds characters + voice actors to an anime. Safe to call on an anime that
-- already has a cast:
--   * a character name that already exists for this anime is REUSED
--     (so you can attach a 2nd voice actor, e.g. an English dub)
--   * a voice actor (same name + language) that already exists is REUSED
--   * an image URL only fills a picture that is still empty
-- p_characters_json format (all keys optional except "name"):
--   [{"name":"Maomao","role_type":"Main","image_url":"https://...",
--     "voice_actor":"Aoi Yuuki","language":"Japanese","voice_actor_image_url":"https://...",
--     "role_priority":"Main"}]
-- Runs inside the caller's transaction (no COMMIT here).
-- ------------------------------------------------------------
DROP PROCEDURE IF EXISTS AddCastToAnime;
DELIMITER $$
CREATE PROCEDURE AddCastToAnime (
    IN p_anime_id        INT UNSIGNED,
    IN p_characters_json JSON
)
BEGIN
    IF p_characters_json IS NOT NULL AND JSON_LENGTH(p_characters_json) > 0 THEN

        DROP TEMPORARY TABLE IF EXISTS tmp_new_cast;

        -- Staging table: gives the JSON values the same collation as the real tables
        CREATE TEMPORARY TABLE tmp_new_cast (
            char_name       VARCHAR(150) NOT NULL,
            role_type       VARCHAR(100) NOT NULL,
            char_image_url  VARCHAR(500) NULL,
            va_name         VARCHAR(150) NULL,
            va_language     VARCHAR(50)  NOT NULL,
            va_image_url    VARCHAR(500) NULL,
            role_priority   VARCHAR(20)  NOT NULL
        ) ENGINE = InnoDB;

        INSERT INTO tmp_new_cast
            (char_name, role_type, char_image_url, va_name, va_language, va_image_url, role_priority)
        SELECT TRIM(j.char_name),
               COALESCE(NULLIF(TRIM(j.role_type), ''), 'Supporting'),
               NULLIF(TRIM(j.char_image), ''),
               NULLIF(TRIM(j.va_name), ''),
               COALESCE(NULLIF(TRIM(j.va_language), ''), 'Japanese'),
               NULLIF(TRIM(j.va_image), ''),
               COALESCE(NULLIF(TRIM(j.role_priority), ''), 'Supporting')
        FROM JSON_TABLE(
            p_characters_json,
            '$[*]' COLUMNS (
                char_name      VARCHAR(150) PATH '$.name',
                role_type      VARCHAR(100) PATH '$.role_type',
                char_image     VARCHAR(500) PATH '$.image_url',
                va_name        VARCHAR(150) PATH '$.voice_actor',
                va_language    VARCHAR(50)  PATH '$.language',
                va_image       VARCHAR(500) PATH '$.voice_actor_image_url',
                role_priority  VARCHAR(20)  PATH '$.role_priority'
            )
        ) AS j
        WHERE j.char_name IS NOT NULL AND CHAR_LENGTH(TRIM(j.char_name)) > 0;

        -- 1) New characters (a name that already exists for this anime is skipped)
        INSERT INTO `Character` (name, role_type, image_url, anime_id)
        SELECT t.char_name, MIN(t.role_type), MAX(t.char_image_url), p_anime_id
        FROM tmp_new_cast t
        WHERE NOT EXISTS (
            SELECT 1 FROM `Character` c
            WHERE c.anime_id = p_anime_id AND c.name = t.char_name
        )
        GROUP BY t.char_name;

        -- 1b) Existing characters that still have no picture get the one supplied
        UPDATE `Character` c
        JOIN (
            SELECT char_name, MAX(char_image_url) AS img
            FROM tmp_new_cast
            WHERE char_image_url IS NOT NULL
            GROUP BY char_name
        ) AS t ON c.anime_id = p_anime_id AND c.name = t.char_name
        SET c.image_url = t.img
        WHERE c.image_url IS NULL;

        -- 2) Voice actors that do not exist yet (matched on name + language)
        INSERT INTO Voice_Actor (name, language, agency, image_url)
        SELECT t.va_name, t.va_language, 'Agency not listed', MAX(t.va_image_url)
        FROM tmp_new_cast t
        WHERE t.va_name IS NOT NULL
          AND NOT EXISTS (
              SELECT 1 FROM Voice_Actor va
              WHERE va.name = t.va_name AND va.language = t.va_language
          )
        GROUP BY t.va_name, t.va_language;

        -- 2b) Existing voice actors that still have no picture get the one supplied
        UPDATE Voice_Actor va
        JOIN (
            SELECT va_name, va_language, MAX(va_image_url) AS img
            FROM tmp_new_cast
            WHERE va_name IS NOT NULL AND va_image_url IS NOT NULL
            GROUP BY va_name, va_language
        ) AS t ON va.name = t.va_name AND va.language = t.va_language
        SET va.image_url = t.img
        WHERE va.image_url IS NULL;

        -- 3) Link character <-> voice actor (skip links that already exist)
        INSERT INTO Voice (voice_actor_id, character_id, role_priority)
        SELECT x.voice_actor_id, x.character_id, x.role_priority
        FROM (
            SELECT MIN(va.voice_actor_id) AS voice_actor_id,
                   c.character_id,
                   MIN(t.role_priority)   AS role_priority
            FROM tmp_new_cast t
            JOIN `Character` c   ON c.anime_id = p_anime_id AND c.name = t.char_name
            JOIN Voice_Actor va  ON va.name = t.va_name AND va.language = t.va_language
            WHERE t.va_name IS NOT NULL
            GROUP BY c.character_id, va.name, va.language
        ) AS x
        WHERE NOT EXISTS (
            SELECT 1 FROM Voice v
            WHERE v.voice_actor_id = x.voice_actor_id AND v.character_id = x.character_id
        );

        DROP TEMPORARY TABLE IF EXISTS tmp_new_cast;
    END IF;
END$$
DELIMITER ;


-- ------------------------------------------------------------
-- AddAnime
-- p_characters_json: optional, same format as AddCastToAnime above
-- ------------------------------------------------------------
DROP PROCEDURE IF EXISTS AddAnime;
DELIMITER $$
CREATE PROCEDURE AddAnime (
    IN p_title           VARCHAR(150),
    IN p_release_type    VARCHAR(30),
    IN p_release_year    INT,
    IN p_synopsis        TEXT,
    IN p_poster_url      VARCHAR(500),
    IN p_studio_id       INT UNSIGNED,
    IN p_admin_id        INT UNSIGNED,
    IN p_genre_ids_json  JSON,
    IN p_characters_json JSON
)
BEGIN
    DECLARE v_anime_id INT UNSIGNED;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        DROP TEMPORARY TABLE IF EXISTS tmp_new_cast;
        RESIGNAL;
    END;

    IF p_admin_id IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM Account
        WHERE account_id = p_admin_id AND account_type = 'Admin' AND account_status = 'Active'
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only an active Admin account can add anime.';
    END IF;

    START TRANSACTION;

    INSERT INTO Anime (title, release_type, release_year, synopsis, poster_url, studio_id, admin_id)
    VALUES (p_title, p_release_type, p_release_year, p_synopsis, p_poster_url, p_studio_id, p_admin_id);

    SET v_anime_id = LAST_INSERT_ID();

    IF p_genre_ids_json IS NOT NULL THEN
        INSERT INTO Anime_Genre (anime_id, genre_id)
        SELECT v_anime_id, requested_genres.genre_id
        FROM JSON_TABLE(
            p_genre_ids_json,
            '$[*]' COLUMNS (genre_id INT UNSIGNED PATH '$')
        ) AS requested_genres;
    END IF;

    CALL AddCastToAnime(v_anime_id, p_characters_json);

    COMMIT;
    SELECT v_anime_id AS anime_id;
END$$
DELIMITER ;


-- ------------------------------------------------------------
-- UpdateAnime  (used by the Edit button on the anime detail page)
--   p_admin_id            must be an ACTIVE Admin account, otherwise nothing is changed
--   p_genre_ids_json      NULL = leave genres alone, [] = remove all, [1,4] = replace
--   p_characters_json     NULL/[] = nothing; otherwise characters / voice actors to ADD
--   p_image_updates_json  NULL = nothing; otherwise
--       {"characters":  [{"character_id":1,"image_url":"https://..."}],
--        "voice_actors":[{"voice_actor_id":2,"image_url":"https://..."}]}
--       (an empty image_url clears the picture)
-- ------------------------------------------------------------
DROP PROCEDURE IF EXISTS UpdateAnime;
DELIMITER $$
CREATE PROCEDURE UpdateAnime (
    IN p_anime_id             INT UNSIGNED,
    IN p_admin_id             INT UNSIGNED,
    IN p_title                VARCHAR(150),
    IN p_release_type         VARCHAR(30),
    IN p_release_year         INT,
    IN p_synopsis             TEXT,
    IN p_poster_url           VARCHAR(500),
    IN p_studio_id            INT UNSIGNED,
    IN p_genre_ids_json       JSON,
    IN p_characters_json      JSON,
    IN p_image_updates_json   JSON
)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        DROP TEMPORARY TABLE IF EXISTS tmp_new_cast, tmp_image_updates;
        RESIGNAL;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM Account
        WHERE account_id = p_admin_id AND account_type = 'Admin' AND account_status = 'Active'
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only an active Admin account can edit anime.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM Anime WHERE anime_id = p_anime_id AND is_deleted = FALSE) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Anime not found or has been deleted.';
    END IF;

    START TRANSACTION;

    UPDATE Anime
    SET title        = p_title,
        release_type = p_release_type,
        release_year = p_release_year,
        synopsis     = NULLIF(TRIM(p_synopsis), ''),
        poster_url   = NULLIF(TRIM(p_poster_url), ''),
        studio_id    = p_studio_id
    WHERE anime_id = p_anime_id;

    IF p_genre_ids_json IS NOT NULL THEN
        DELETE FROM Anime_Genre WHERE anime_id = p_anime_id;

        INSERT INTO Anime_Genre (anime_id, genre_id)
        SELECT DISTINCT p_anime_id, requested_genres.genre_id
        FROM JSON_TABLE(
            p_genre_ids_json,
            '$[*]' COLUMNS (genre_id INT UNSIGNED PATH '$')
        ) AS requested_genres;
    END IF;

    -- Pictures for characters / voice actors that already exist
    IF p_image_updates_json IS NOT NULL THEN
        DROP TEMPORARY TABLE IF EXISTS tmp_image_updates;
        CREATE TEMPORARY TABLE tmp_image_updates (
            kind       VARCHAR(12)  NOT NULL,
            entity_id  INT UNSIGNED NOT NULL,
            image_url  VARCHAR(500) NULL
        ) ENGINE = InnoDB;

        INSERT INTO tmp_image_updates (kind, entity_id, image_url)
        SELECT 'character', jc.entity_id, NULLIF(TRIM(jc.image_url), '')
        FROM JSON_TABLE(
            p_image_updates_json, '$.characters[*]' COLUMNS (
                entity_id  INT UNSIGNED PATH '$.character_id',
                image_url  VARCHAR(500) PATH '$.image_url'
            )
        ) AS jc
        WHERE jc.entity_id IS NOT NULL
        UNION ALL
        SELECT 'voice_actor', jv.entity_id, NULLIF(TRIM(jv.image_url), '')
        FROM JSON_TABLE(
            p_image_updates_json, '$.voice_actors[*]' COLUMNS (
                entity_id  INT UNSIGNED PATH '$.voice_actor_id',
                image_url  VARCHAR(500) PATH '$.image_url'
            )
        ) AS jv
        WHERE jv.entity_id IS NOT NULL;

        -- only characters that belong to THIS anime can be changed
        UPDATE `Character` c
        JOIN tmp_image_updates u ON u.kind = 'character' AND u.entity_id = c.character_id
        SET c.image_url = u.image_url
        WHERE c.anime_id = p_anime_id;

        -- only voice actors that voice a character of THIS anime can be changed
        UPDATE Voice_Actor va
        JOIN tmp_image_updates u ON u.kind = 'voice_actor' AND u.entity_id = va.voice_actor_id
        SET va.image_url = u.image_url
        WHERE EXISTS (
            SELECT 1
            FROM Voice v
            JOIN `Character` c ON c.character_id = v.character_id
            WHERE v.voice_actor_id = va.voice_actor_id AND c.anime_id = p_anime_id
        );

        DROP TEMPORARY TABLE IF EXISTS tmp_image_updates;
    END IF;

    -- New characters / voice actors
    CALL AddCastToAnime(p_anime_id, p_characters_json);

    COMMIT;
    SELECT p_anime_id AS anime_id;
END$$
DELIMITER ;


DROP PROCEDURE IF EXISTS ToggleBookmark;
DELIMITER $$
CREATE PROCEDURE ToggleBookmark (
    IN p_viewer_id INT UNSIGNED,
    IN p_anime_id  INT UNSIGNED
)
BEGIN
    DECLARE v_exists INT DEFAULT 0;

    IF NOT EXISTS (
        SELECT 1 FROM Account a
        WHERE a.account_id = p_viewer_id AND a.account_type = 'Viewer' AND a.account_status = 'Active'
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only active Viewers can toggle bookmarks.';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM Anime WHERE anime_id = p_anime_id AND is_deleted = FALSE
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Anime does not exist or is deleted.';
    END IF;

    SELECT COUNT(*) INTO v_exists FROM Bookmark WHERE viewer_id = p_viewer_id AND anime_id = p_anime_id;

    IF v_exists > 0 THEN
        DELETE FROM Bookmark WHERE viewer_id = p_viewer_id AND anime_id = p_anime_id;
        SELECT 'removed' AS action;
    ELSE
        INSERT INTO Bookmark (viewer_id, anime_id) VALUES (p_viewer_id, p_anime_id);
        SELECT 'added' AS action;
    END IF;
END$$
DELIMITER ;


DROP PROCEDURE IF EXISTS SoftDeleteAnime;
DELIMITER $$
CREATE PROCEDURE SoftDeleteAnime (IN p_anime_id INT UNSIGNED)
BEGIN
    UPDATE Anime SET is_deleted = TRUE WHERE anime_id = p_anime_id;
    IF ROW_COUNT() = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Anime does not exist or is already deleted.';
    END IF;
END$$
DELIMITER ;

DROP PROCEDURE IF EXISTS RestoreAnime;
DELIMITER $$
CREATE PROCEDURE RestoreAnime (IN p_anime_id INT UNSIGNED)
BEGIN
    UPDATE Anime SET is_deleted = FALSE WHERE anime_id = p_anime_id;
    IF ROW_COUNT() = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Anime does not exist or is active.';
    END IF;
END$$
DELIMITER ;


-- ------------------------------------------------------------
-- UpdateWatchStatus  (My Bookmarks page: Plan to watch / Watching / Completed)
-- ------------------------------------------------------------
DROP PROCEDURE IF EXISTS UpdateWatchStatus;
DELIMITER $$
CREATE PROCEDURE UpdateWatchStatus (
    IN p_viewer_id INT UNSIGNED,
    IN p_anime_id  INT UNSIGNED,
    IN p_status    VARCHAR(20)
)
BEGIN
    IF p_status IS NULL OR p_status NOT IN ('Watching', 'Completed', 'Plan to watch') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid watch status.';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM Account a
        WHERE a.account_id = p_viewer_id AND a.account_type = 'Viewer' AND a.account_status = 'Active'
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only active Viewers can change a watch status.';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM Bookmark WHERE viewer_id = p_viewer_id AND anime_id = p_anime_id
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Bookmark the anime first, then set its watch status.';
    END IF;

    UPDATE Bookmark SET watch_status = p_status
    WHERE viewer_id = p_viewer_id AND anime_id = p_anime_id;

    SELECT p_status AS watch_status;
END$$
DELIMITER ;


-- ------------------------------------------------------------
-- SetAccountStatus  (Admin > Accounts page: ban / reactivate)
-- A banned Viewer is already blocked from reviews and bookmarks by the
-- triggers/procedures above; a banned Admin can no longer edit or add anime.
-- ------------------------------------------------------------
DROP PROCEDURE IF EXISTS SetAccountStatus;
DELIMITER $$
CREATE PROCEDURE SetAccountStatus (
    IN p_admin_id    INT UNSIGNED,
    IN p_account_id  INT UNSIGNED,
    IN p_status      VARCHAR(10)
)
BEGIN
    IF p_status IS NULL OR p_status NOT IN ('Active', 'Banned') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid account status.';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM Account
        WHERE account_id = p_admin_id AND account_type = 'Admin' AND account_status = 'Active'
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only an active Admin account can change account status.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM Account WHERE account_id = p_account_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Account not found.';
    END IF;

    IF p_admin_id = p_account_id THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'You cannot change your own account status.';
    END IF;

    UPDATE Account SET account_status = p_status WHERE account_id = p_account_id;

    SELECT account_id, username, account_type, account_status
    FROM Account WHERE account_id = p_account_id;
END$$
DELIMITER ;


-- ------------------------------------------------------------
-- SearchAnimeByCategory  (reads the ActiveAnime* views and AnimeRatingSummary)
-- Returns one row per anime. hit_* columns say WHAT matched.
-- ------------------------------------------------------------
DROP PROCEDURE IF EXISTS SearchAnimeByCategory;
DELIMITER $$
CREATE PROCEDURE SearchAnimeByCategory (
    IN p_category VARCHAR(50),   -- 'All' | 'Title' | 'Genres' | 'Studios' | 'Voice Actors' | 'Characters'
    IN p_search   VARCHAR(150)
)
BEGIN
    DECLARE v_cat     VARCHAR(50);
    DECLARE v_term    VARCHAR(500);
    DECLARE v_search  VARCHAR(500);
    DECLARE v_known   BOOLEAN;
    DECLARE v_title   BOOLEAN;
    DECLARE v_studio  BOOLEAN;
    DECLARE v_genre   BOOLEAN;
    DECLARE v_char    BOOLEAN;
    DECLARE v_voice   BOOLEAN;

    SET v_cat  = COALESCE(NULLIF(TRIM(p_category), ''), 'All');
    SET v_term = COALESCE(TRIM(p_search), '');

    -- Escape LIKE wildcards so a typed % or _ is searched literally
    SET v_term   = REPLACE(REPLACE(REPLACE(v_term, '\\', '\\\\'), '%', '\\%'), '_', '\\_');
    SET v_search = CONCAT('%', v_term, '%');

    -- Which fields are searched? Unknown category names behave like 'All'.
    SET v_known  = v_cat IN ('Title', 'Studios', 'Genres', 'Characters', 'Voice Actors');
    SET v_title  = (NOT v_known) OR v_cat = 'Title';
    SET v_studio = (NOT v_known) OR v_cat = 'Studios';
    SET v_genre  = (NOT v_known) OR v_cat = 'Genres';
    SET v_char   = (NOT v_known) OR v_cat = 'Characters';
    SET v_voice  = (NOT v_known) OR v_cat = 'Voice Actors';

    SELECT
        m.anime_id, m.title, m.release_type, m.release_year, m.synopsis, m.poster_url,
        m.studio_id, m.studio_name, m.genres, m.avg_rating, m.review_count,
        m.hit_title, m.hit_studio, m.hit_genres, m.hit_characters, m.hit_voice_actors,
        CONCAT_WS(', ',
            IF(m.hit_title, 'Title', NULL),
            IF(m.hit_studio, 'Studio', NULL),
            IF(m.hit_genres IS NOT NULL, 'Genre', NULL),
            IF(m.hit_characters IS NOT NULL, 'Character', NULL),
            IF(m.hit_voice_actors IS NOT NULL, 'Voice Actor', NULL)
        ) AS matched_category,
        CONCAT_WS(', ', m.hit_genres, m.hit_characters, m.hit_voice_actors) AS matched_item_name
    FROM (
        SELECT
            a.anime_id, a.title, a.release_type, a.release_year, a.synopsis, a.poster_url,
            a.studio_id, a.studio_name,

            (SELECT GROUP_CONCAT(DISTINCT g.genre_name ORDER BY g.genre_name SEPARATOR ', ')
               FROM ActiveAnimeGenres g
              WHERE g.anime_id = a.anime_id) AS genres,

            COALESCE((SELECT rs.avg_rating   FROM AnimeRatingSummary rs WHERE rs.anime_id = a.anime_id), 0) AS avg_rating,
            COALESCE((SELECT rs.review_count FROM AnimeRatingSummary rs WHERE rs.anime_id = a.anime_id), 0) AS review_count,

            (v_title AND a.title LIKE v_search)        AS hit_title,
            (v_studio AND a.studio_name LIKE v_search) AS hit_studio,

            (SELECT GROUP_CONCAT(DISTINCT g.genre_name ORDER BY g.genre_name SEPARATOR ', ')
               FROM ActiveAnimeGenres g
              WHERE v_genre AND g.anime_id = a.anime_id
                AND g.genre_name LIKE v_search) AS hit_genres,

            (SELECT GROUP_CONCAT(DISTINCT c.name ORDER BY c.name SEPARATOR ', ')
               FROM `Character` c
              WHERE v_char AND c.anime_id = a.anime_id
                AND c.name LIKE v_search) AS hit_characters,

            (SELECT GROUP_CONCAT(DISTINCT va.name ORDER BY va.name SEPARATOR ', ')
               FROM `Character` c
               JOIN Voice v ON v.character_id = c.character_id
               JOIN Voice_Actor va ON va.voice_actor_id = v.voice_actor_id
              WHERE v_voice AND c.anime_id = a.anime_id
                AND va.name LIKE v_search) AS hit_voice_actors

        FROM ActiveAnimeCatalog a
    ) AS m
    WHERE (   m.hit_title
           OR m.hit_studio
           OR m.hit_genres IS NOT NULL
           OR m.hit_characters IS NOT NULL
           OR m.hit_voice_actors IS NOT NULL)
    ORDER BY m.hit_title DESC, m.release_year DESC, m.title ASC;
END$$
DELIMITER ;

-- ============================================================
-- 7b. AUTHENTICATION PROCEDURES AND TRIGGER
-- The Node server checks the password with bcrypt (MySQL cannot); everything
-- about sessions and login throttling lives here in the database.
-- ============================================================

-- Finds the account a person is trying to log in to (by username OR e-mail).
DROP PROCEDURE IF EXISTS GetLoginAccount;
DELIMITER $$
CREATE PROCEDURE GetLoginAccount (IN p_identifier VARCHAR(150))
BEGIN
    SELECT account_id, username, email, password_hash, account_type, account_status
    FROM Account
    WHERE username = p_identifier OR email = p_identifier
    ORDER BY (username = p_identifier) DESC
    LIMIT 1;
END$$
DELIMITER ;


-- How many recent FAILED tries exist for this username/e-mail and for this IP?
-- Failures before the last successful login do not count. Also returns how many
-- seconds until the oldest counted failure leaves the time window.
DROP PROCEDURE IF EXISTS GetLoginThrottle;
DELIMITER $$
CREATE PROCEDURE GetLoginThrottle (
    IN p_identifier      VARCHAR(150),
    IN p_ip              VARCHAR(45),
    IN p_window_minutes  INT
)
BEGIN
    DECLARE v_since      DATETIME;
    DECLARE v_last_ok    DATETIME;
    DECLARE v_id_count   INT;
    DECLARE v_id_oldest  DATETIME;
    DECLARE v_ip_count   INT;
    DECLARE v_ip_oldest  DATETIME;

    SET v_since = DATE_SUB(NOW(), INTERVAL p_window_minutes MINUTE);

    SELECT MAX(attempted_at) INTO v_last_ok
    FROM LoginAttempt
    WHERE identifier = p_identifier AND was_successful = TRUE;

    SELECT COUNT(*), MIN(attempted_at) INTO v_id_count, v_id_oldest
    FROM LoginAttempt
    WHERE identifier = p_identifier
      AND was_successful = FALSE
      AND attempted_at > v_since
      AND (v_last_ok IS NULL OR attempted_at > v_last_ok);

    SELECT COUNT(*), MIN(attempted_at) INTO v_ip_count, v_ip_oldest
    FROM LoginAttempt
    WHERE p_ip IS NOT NULL
      AND ip_address = p_ip
      AND was_successful = FALSE
      AND attempted_at > v_since;

    SELECT v_id_count AS identifier_failures,
           COALESCE(TIMESTAMPDIFF(SECOND, NOW(), DATE_ADD(v_id_oldest, INTERVAL p_window_minutes MINUTE)), 0) AS identifier_retry_seconds,
           v_ip_count AS ip_failures,
           COALESCE(TIMESTAMPDIFF(SECOND, NOW(), DATE_ADD(v_ip_oldest, INTERVAL p_window_minutes MINUTE)), 0) AS ip_retry_seconds;
END$$
DELIMITER ;


DROP PROCEDURE IF EXISTS RecordLoginAttempt;
DELIMITER $$
CREATE PROCEDURE RecordLoginAttempt (
    IN p_identifier  VARCHAR(150),
    IN p_account_id  INT UNSIGNED,
    IN p_success     BOOLEAN,
    IN p_ip          VARCHAR(45)
)
BEGIN
    INSERT INTO LoginAttempt (identifier, account_id, was_successful, ip_address)
    VALUES (p_identifier, p_account_id, p_success, p_ip);

    -- housekeeping: keep 30 days of history
    DELETE FROM LoginAttempt WHERE attempted_at < DATE_SUB(NOW(), INTERVAL 30 DAY);
END$$
DELIMITER ;


-- Starts a session. Only an ACTIVE account can log in, and an account keeps at most 10 sessions.
DROP PROCEDURE IF EXISTS CreateSession;
DELIMITER $$
CREATE PROCEDURE CreateSession (
    IN p_account_id   INT UNSIGNED,
    IN p_token_hash   CHAR(64),
    IN p_ttl_minutes  INT,
    IN p_ip           VARCHAR(45),
    IN p_user_agent   VARCHAR(255)
)
BEGIN
    IF p_ttl_minutes IS NULL OR p_ttl_minutes < 1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A session must last at least 1 minute.';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM Account WHERE account_id = p_account_id AND account_status = 'Active'
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only an active account can log in.';
    END IF;

    -- housekeeping: forget sessions that already ran out
    DELETE FROM UserSession WHERE expires_at <= NOW();

    INSERT INTO UserSession (token_hash, account_id, expires_at, ip_address, user_agent)
    VALUES (p_token_hash, p_account_id, DATE_ADD(NOW(), INTERVAL p_ttl_minutes MINUTE), p_ip, p_user_agent);

    -- keep only the 10 newest sessions of this account
    DELETE FROM UserSession
    WHERE account_id = p_account_id
      AND token_hash NOT IN (
          SELECT keep.token_hash FROM (
              SELECT token_hash FROM UserSession
              WHERE account_id = p_account_id
              ORDER BY created_at DESC, token_hash
              LIMIT 10
          ) AS keep
      );

    SELECT expires_at FROM UserSession WHERE token_hash = p_token_hash;
END$$
DELIMITER ;


-- Who is behind this cookie? Returns NO row when the session is unknown, expired,
-- or the account is banned.
DROP PROCEDURE IF EXISTS GetSessionAccount;
DELIMITER $$
CREATE PROCEDURE GetSessionAccount (IN p_token_hash CHAR(64))
BEGIN
    UPDATE UserSession
    SET last_seen_at = NOW()
    WHERE token_hash = p_token_hash
      AND expires_at > NOW()
      AND last_seen_at < DATE_SUB(NOW(), INTERVAL 1 MINUTE);

    SELECT a.account_id, a.username, a.email, a.account_type, a.account_status,
           ad.admin_level,
           s.expires_at AS session_expires_at
    FROM UserSession s
    JOIN Account a ON a.account_id = s.account_id
    LEFT JOIN Admin ad ON ad.admin_id = a.account_id
    WHERE s.token_hash = p_token_hash
      AND s.expires_at > NOW()
      AND a.account_status = 'Active';
END$$
DELIMITER ;


-- Logout of ONE browser
DROP PROCEDURE IF EXISTS DestroySession;
DELIMITER $$
CREATE PROCEDURE DestroySession (IN p_token_hash CHAR(64))
BEGIN
    DELETE FROM UserSession WHERE token_hash = p_token_hash;
END$$
DELIMITER ;


-- Logout of all browsers of an account (optionally keeping one, e.g. the current one)
DROP PROCEDURE IF EXISTS DestroyAccountSessions;
DELIMITER $$
CREATE PROCEDURE DestroyAccountSessions (
    IN p_account_id       INT UNSIGNED,
    IN p_keep_token_hash  CHAR(64)
)
BEGIN
    DELETE FROM UserSession
    WHERE account_id = p_account_id
      AND (p_keep_token_hash IS NULL OR token_hash <> p_keep_token_hash);

    SELECT ROW_COUNT() AS sessions_removed;
END$$
DELIMITER ;


-- Saves a new password hash and logs out every OTHER browser of that account.
DROP PROCEDURE IF EXISTS ChangePassword;
DELIMITER $$
CREATE PROCEDURE ChangePassword (
    IN p_account_id       INT UNSIGNED,
    IN p_new_hash         VARCHAR(255),
    IN p_keep_token_hash  CHAR(64)
)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    IF p_new_hash IS NULL OR CHAR_LENGTH(p_new_hash) < 20 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid password hash.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM Account WHERE account_id = p_account_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Account not found.';
    END IF;

    START TRANSACTION;

    UPDATE Account SET password_hash = p_new_hash WHERE account_id = p_account_id;

    DELETE FROM UserSession
    WHERE account_id = p_account_id
      AND (p_keep_token_hash IS NULL OR token_hash <> p_keep_token_hash);

    COMMIT;
END$$
DELIMITER ;


-- Banning an account (by ANY route, even a manual UPDATE) logs it out immediately.
DROP TRIGGER IF EXISTS EndSessionsWhenAccountBanned;
DELIMITER $$
CREATE TRIGGER EndSessionsWhenAccountBanned
AFTER UPDATE ON Account
FOR EACH ROW
BEGIN
    IF NEW.account_status = 'Banned' AND OLD.account_status <> 'Banned' THEN
        DELETE FROM UserSession WHERE account_id = NEW.account_id;
    END IF;
END$$
DELIMITER ;

-- ============================================================
-- 8. VIEWS
-- ============================================================

CREATE VIEW ActiveAnimeCatalog AS
SELECT
    a.anime_id, a.title, a.release_type, a.release_year,
    a.synopsis, a.poster_url, s.studio_id, s.name AS studio_name
FROM Anime a
JOIN Studio s ON s.studio_id = a.studio_id
WHERE a.is_deleted = FALSE;

CREATE VIEW ActiveAnimeGenres AS
SELECT a.anime_id, a.title, g.genre_id, g.genre_name
FROM Anime a
JOIN Anime_Genre ag ON ag.anime_id = a.anime_id
JOIN Genre g ON g.genre_id = ag.genre_id
WHERE a.is_deleted = FALSE;

-- Average rating + number of reviews per anime (anime with no reviews have no row)
CREATE VIEW AnimeRatingSummary AS
SELECT r.anime_id,
       ROUND(AVG(r.rating_score), 1) AS avg_rating,
       COUNT(*)                      AS review_count
FROM Review r
GROUP BY r.anime_id;

-- ============================================================
-- 9. COMPLETE DATA INSERTS
-- ============================================================

INSERT INTO Genre (genre_name) VALUES 
('Action'), ('Adventure'), ('Comedy'), ('Drama'), ('Fantasy'),
('Horror'), ('Mystery'), ('Romance'), ('Sci-Fi'), ('Slice of Life'),
('Sports'), ('Supernatural'), ('Thriller'), ('Mecha'), ('Music'),
('Psychological'), ('Isekai'), ('Historical'), ('School'), ('Seinen'),
('Shoujo'), ('Shounen'), ('Josei'), ('Super Power'), ('Magic'),
('Military'), ('Space'), ('Martial Arts'), ('Vampire'), ('Demons');

INSERT INTO Studio (name, founded_year) VALUES 
('TMS Entertainment', 1946), ('Toei Animation', 1948), ('Tatsunoko Production', 1962),
('Madhouse', 1972), ('Bandai Namco Filmworks', 1972), ('Shaft', 1975),
('Studio Deen', 1975), ('Studio Pierrot', 1979), ('Kyoto Animation', 1981),
('Gainax', 1984), ('Studio Ghibli', 1985), ('J.C.Staff', 1986),
('Production I.G', 1987), ('OLM', 1994), ('Brain''s Base', 1996),
('Studio Bones', 1998), ('P.A. Works', 2000), ('ufotable', 2000),
('Orange', 2004), ('A-1 Pictures', 2005), ('David Production', 2007),
('Silver Link', 2007), ('White Fox', 2007), ('Kinema Citrus', 2008),
('MAPPA', 2011), ('Studio Trigger', 2011), ('Lerche', 2011),
('Studio Colorido', 2011), ('Wit Studio', 2012), ('Liden Films', 2012),
('Science SARU', 2013), ('CloverWorks', 2018), ('Studio Bind', 2018),
('Studio Kafka', 2020);

-- ------------------------------------------------------------
-- DEMO LOGINS
-- (the long $2b$10$... text is its bcrypt hash; the website never stores a plain password).
-- To use another password:  node make_password_hash.js "MyNewPassword"  and paste the result here.
-- ------------------------------------------------------------

-- Ensure clean sample accounts exist with proper subtype table records
DELETE FROM Account WHERE username IN ('demo_admin', 'admin_sarah', 'john_doe', 'dev_alex', 'mika_sato');

-- Insert Admin Account via Stored Procedure (creates row in Account AND Admin table)
CALL CreateAccount('demo_admin', '$2b$10$QsaZqIzxfkh2PbnvsbLFS.txRdGdgqs/un1rryRXa81RHa4l76TAS', 'admin@example.com', 'Admin', '1990-05-15', 1, NULL);
CALL CreateAccount('admin_sarah', '$2b$10$bFbvp9/S1Qbum4Vp2cW7F.EZAYDxjLnK6Ck1ZztVy30OHvZcfmGHO', 'sarah@example.com', 'Admin', '1992-10-10', 1, NULL);

-- Insert Viewer Account via Stored Procedure (creates row in Account AND Viewer table)
CALL CreateAccount('john_doe', '$2b$10$P.acUBgBk6wiSJ4xAFZHKuX0JcYuYqTZql9Kf/XUxPs7FxGpxbMta', 'john@example.com', 'Viewer', '2000-01-10', NULL, NULL);

-- Developer account (uses the Developer table; sees the System page) and a 2nd Viewer to practise banning on
CALL CreateAccount('dev_alex', '$2b$10$llR7tDEUk0bn4isctaCFHubeKqvaoFUXKutA3KETYoRZW5MV6HcFK', 'dev@example.com', 'Developer', '1995-03-20', NULL, 'DEV-KEY-0001');
CALL CreateAccount('mika_sato', '$2b$10$EelBduDkCYIs9iIItdYgjOCubimqr.HfQZA5Z9aXL7/sdvgjf2eOG', 'mika@example.com', 'Viewer', '1998-07-02', NULL, NULL);

SHOW PROCEDURE STATUS WHERE Db = 'animation_production';

-- ============================================================
-- 10. SAMPLE CATALOGUE (so every search category has data to find)
--     Voice-actor agencies are placeholders; edit or delete freely.
-- ============================================================

SET @seed_admin = (SELECT account_id FROM Account WHERE username = 'demo_admin');

-- poster_url = direct link to the poster image (any https image URL works).
-- Change one later with:  UPDATE Anime SET poster_url = 'https://...' WHERE title = '...';
INSERT INTO Anime (title, release_type, release_year, synopsis, poster_url, studio_id, admin_id)
SELECT t.title, t.release_type, t.release_year, t.synopsis, t.poster_url, st.studio_id, @seed_admin
FROM (
    SELECT 'Attack on Titan' AS title, 'TV' AS release_type, 2013 AS release_year, 'Humanity survives behind towering walls until a colossal breach unleashes man-eating giants, and a young recruit swears to fight back.' AS synopsis, 'https://cdn.myanimelist.net/images/anime/10/47347l.jpg' AS poster_url, 'Wit Studio' AS studio_name
    UNION ALL SELECT 'Fullmetal Alchemist: Brotherhood', 'TV', 2009, 'Two brothers use alchemy in a desperate attempt to undo a terrible loss, and are drawn into a conspiracy at the heart of their country.', 'https://cdn.myanimelist.net/images/anime/1208/94745l.jpg', 'Studio Bones'
    UNION ALL SELECT 'Demon Slayer: Kimetsu no Yaiba', 'TV', 2019, 'After his family is attacked by demons, a kind-hearted boy trains as a demon slayer to find a cure for his sister.', 'https://cdn.myanimelist.net/images/anime/1286/99889l.jpg', 'ufotable'
    UNION ALL SELECT 'Spirited Away', 'Movie', 2001, 'A young girl wanders into a spirit world and must work in a bathhouse for spirits to free her parents and find her way home.', 'https://cdn.myanimelist.net/images/anime/6/79597l.jpg', 'Studio Ghibli'
    UNION ALL SELECT 'Death Note', 'TV', 2006, 'A brilliant student finds a notebook that can kill anyone whose name is written in it, and a famous detective sets out to stop him.', 'https://cdn.myanimelist.net/images/anime/9/9453l.jpg', 'Madhouse'
    UNION ALL SELECT 'Jujutsu Kaisen', 'TV', 2020, 'A high schooler swallows a cursed object to protect his friends and enters a hidden world of sorcerers who fight curses.', 'https://cdn.myanimelist.net/images/anime/1171/109222l.jpg', 'MAPPA'
    UNION ALL SELECT 'Violet Evergarden', 'TV', 2018, 'A former soldier takes a job writing letters for other people, hoping to understand the last words she was given in war.', 'https://cdn.myanimelist.net/images/anime/1795/95088l.jpg', 'Kyoto Animation'
    UNION ALL SELECT 'Hunter x Hunter', 'TV', 2011, 'A boy sets out to become a Hunter, an elite adventurer, in the hope of finding the father who left him behind.', 'https://cdn.myanimelist.net/images/anime/1337/99013l.jpg', 'Madhouse'
    UNION ALL SELECT 'Steins;Gate', 'TV', 2011, 'A self-proclaimed mad scientist discovers a way to send messages to the past, and every small change sets off serious consequences.', 'https://cdn.myanimelist.net/images/anime/1935/127974l.jpg', 'White Fox'
) AS t
JOIN Studio st ON st.name = t.studio_name COLLATE utf8mb4_0900_ai_ci;

INSERT INTO Anime_Genre (anime_id, genre_id)
SELECT a.anime_id, g.genre_id
FROM (
    SELECT 'Attack on Titan' AS title, 'Action' AS genre_name
    UNION ALL SELECT 'Attack on Titan', 'Drama'
    UNION ALL SELECT 'Attack on Titan', 'Mystery'
    UNION ALL SELECT 'Fullmetal Alchemist: Brotherhood', 'Action'
    UNION ALL SELECT 'Fullmetal Alchemist: Brotherhood', 'Adventure'
    UNION ALL SELECT 'Fullmetal Alchemist: Brotherhood', 'Fantasy'
    UNION ALL SELECT 'Fullmetal Alchemist: Brotherhood', 'Drama'
    UNION ALL SELECT 'Demon Slayer: Kimetsu no Yaiba', 'Action'
    UNION ALL SELECT 'Demon Slayer: Kimetsu no Yaiba', 'Demons'
    UNION ALL SELECT 'Demon Slayer: Kimetsu no Yaiba', 'Historical'
    UNION ALL SELECT 'Demon Slayer: Kimetsu no Yaiba', 'Supernatural'
    UNION ALL SELECT 'Demon Slayer: Kimetsu no Yaiba', 'Shounen'
    UNION ALL SELECT 'Spirited Away', 'Adventure'
    UNION ALL SELECT 'Spirited Away', 'Fantasy'
    UNION ALL SELECT 'Spirited Away', 'Supernatural'
    UNION ALL SELECT 'Death Note', 'Mystery'
    UNION ALL SELECT 'Death Note', 'Psychological'
    UNION ALL SELECT 'Death Note', 'Supernatural'
    UNION ALL SELECT 'Death Note', 'Thriller'
    UNION ALL SELECT 'Jujutsu Kaisen', 'Action'
    UNION ALL SELECT 'Jujutsu Kaisen', 'Supernatural'
    UNION ALL SELECT 'Jujutsu Kaisen', 'School'
    UNION ALL SELECT 'Jujutsu Kaisen', 'Shounen'
    UNION ALL SELECT 'Violet Evergarden', 'Drama'
    UNION ALL SELECT 'Violet Evergarden', 'Fantasy'
    UNION ALL SELECT 'Violet Evergarden', 'Slice of Life'
    UNION ALL SELECT 'Hunter x Hunter', 'Action'
    UNION ALL SELECT 'Hunter x Hunter', 'Adventure'
    UNION ALL SELECT 'Hunter x Hunter', 'Fantasy'
    UNION ALL SELECT 'Hunter x Hunter', 'Shounen'
    UNION ALL SELECT 'Steins;Gate', 'Sci-Fi'
    UNION ALL SELECT 'Steins;Gate', 'Thriller'
    UNION ALL SELECT 'Steins;Gate', 'Drama'
) AS t
JOIN Anime a ON a.title = t.title COLLATE utf8mb4_0900_ai_ci
JOIN Genre g ON g.genre_name = t.genre_name COLLATE utf8mb4_0900_ai_ci;

-- Picture slots: image_url is NULL for now (the site shows the person's initials).
-- Paste a direct image link in place of NULL, or set one later with:
--   UPDATE Voice_Actor  SET image_url = 'https://...' WHERE name = 'Yuki Kaji';
--   UPDATE `Character`  SET image_url = 'https://...' WHERE name = 'Eren Yeager';
-- (or use the Edit button on an anime's detail page while logged in as an Admin)
INSERT INTO Voice_Actor (name, language, agency, image_url)
VALUES
('Yuki Kaji', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95672-T33YV7yCDKnL.png'),
('Yui Ishikawa', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n100142-k6RP0HzXffUG.png'),
('Marina Inoue', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95158-OLhgs8zv5xsp.jpg'),
('Romi Park', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95082-pNGbnYv4cHAK.png'),
('Rie Kugimiya', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95008-2y0EeuSTHIri.png'),
('Shinichiro Miki', 'Japanese', 'Agency not listed', NULL),
('Natsuki Hanae', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n111635-L385UcjTKCBq.png'),
('Akari Kito', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n119722-Ls7ORfBejJEP.jpg'),
('Hiro Shimono', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95356-PFaZRlI9oJ56.png'),
('Rumi Hiiragi', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95772-ZfrpB9g3cspO.png'),
('Miyu Irino', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95088-BHyqnkadBEqi.png'),
('Mari Natsuki', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95946-bi8U3gyWQH3J.png'),
('Mamoru Miyano', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95065-eyynywrhombR.png'),
('Kappei Yamaguchi', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95067-hqIpNxMfAuN2.png'),
('Shido Nakamura', 'Japanese', 'Agency not listed', NULL),
('Junya Enoki', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n119319-yIrrUOUaJuSm.png'),
('Yuichi Nakamura', 'Japanese', 'Agency not listed', NULL),
('Yuma Uchida', 'Japanese', 'Agency not listed', NULL),
('Daisuke Namikawa', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95087-6dlBBbejsPyg.png'),
('Takehito Koyasu', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95160-jWevcH7BmfE1.jpg'),
('Megumi Han', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n107961-aMetTdEFTi2W.jpg'),
('Mariya Ise', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95655-cR519BXmteKA.png'),
('Miyuki Sawashiro', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95099-jKP4LfPWqetk.jpg'),
('Asami Imai', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n103662-1gAPfy3TvPK8.png'),
('Kana Hanazawa', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95185-x8ZYvtN7SegC.png');

INSERT INTO `Character` (name, role_type, image_url, anime_id)
SELECT t.character_name, t.role_type, t.image_url, a.anime_id
FROM (
    SELECT 'Eren Yeager' AS character_name, 'Protagonist' AS role_type, 'https://s4.anilist.co/file/anilistcdn/character/large/b40882-dsj7IP943WFF.jpg' AS image_url, 'Attack on Titan' AS anime_title
    UNION ALL SELECT 'Mikasa Ackerman', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b40881-F3gr1PkreDvj.png', 'Attack on Titan'
    UNION ALL SELECT 'Armin Arlert', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b46494-g7xYYuBtYPnO.png', 'Attack on Titan'
    UNION ALL SELECT 'Edward Elric', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b80-26EhwSsSqQ50.png', 'Fullmetal Alchemist: Brotherhood'
    UNION ALL SELECT 'Alphonse Elric', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b71-1W4panC53vfs.png', 'Fullmetal Alchemist: Brotherhood'
    UNION ALL SELECT 'Roy Mustang', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b75-IkEpzO21LgFy.jpg', 'Fullmetal Alchemist: Brotherhood'
    UNION ALL SELECT 'Tanjiro Kamado', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b126071-BTNEc1nRIv68.png', 'Demon Slayer: Kimetsu no Yaiba'
    UNION ALL SELECT 'Nezuko Kamado', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b127518-NRlq1CQ1v1ro.png', 'Demon Slayer: Kimetsu no Yaiba'
    UNION ALL SELECT 'Zenitsu Agatsuma', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b129131-FZrQ7lSlxmEr.png', 'Demon Slayer: Kimetsu no Yaiba'
    UNION ALL SELECT 'Chihiro Ogino', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b11-TA5Nuk7EDUZG.jpg', 'Spirited Away'
    UNION ALL SELECT 'Haku', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b12-tCKu8yK5kFL5.jpg', 'Spirited Away'
    UNION ALL SELECT 'Yubaba', 'Antagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b68-moBLY2WO2am3.png', 'Spirited Away'
    UNION ALL SELECT 'Light Yagami', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b30-lyFExKyDhefc.jpg', 'Death Note'
    UNION ALL SELECT 'L', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b27-Z5O02kQUydpT.jpg', 'Death Note'
    UNION ALL SELECT 'Ryuk', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b28-ivA7UGnfE40a.png', 'Death Note'
    UNION ALL SELECT 'Yuji Itadori', 'Protagonist', 'https://media.kitsu.app/character/105902/image/7fddba940feccb98fbc613fce4fe2a8e.jpg', 'Jujutsu Kaisen'
    UNION ALL SELECT 'Satoru Gojo', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b127691-9zqh1xpIubn7.png', 'Jujutsu Kaisen'
    UNION ALL SELECT 'Megumi Fushiguro', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b126635-L0y3I92JSUkN.png', 'Jujutsu Kaisen'
    UNION ALL SELECT 'Violet Evergarden', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b384-AoWCsQyG0WI7.png', 'Violet Evergarden'
    UNION ALL SELECT 'Gilbert Bougainvillea', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b385-pKGCy3oYWxRa.png', 'Violet Evergarden'
    UNION ALL SELECT 'Claudia Hodgins', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b4716-8uiG2k2xQKvN.png', 'Violet Evergarden'
    UNION ALL SELECT 'Gon Freecss', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b35252-DY9TW6pusqeh.png', 'Hunter x Hunter'
    UNION ALL SELECT 'Killua Zoldyck', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b34470-Jw2LXZBL5R8i.png', 'Hunter x Hunter'
    UNION ALL SELECT 'Kurapika', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b35253-u6QVgLLyHq2W.png', 'Hunter x Hunter'
    UNION ALL SELECT 'Rintaro Okabe', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b90169-4wr1Zehnsac8.png', 'Steins;Gate'
    UNION ALL SELECT 'Kurisu Makise', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b124790-QR7zyemTK0zq.png', 'Steins;Gate'
    UNION ALL SELECT 'Mayuri Shiina', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b124799-htaqVGZd83GW.jpg', 'Steins;Gate'
) AS t
JOIN Anime a ON a.title = t.anime_title COLLATE utf8mb4_0900_ai_ci;

INSERT INTO Voice (voice_actor_id, character_id, role_priority)
SELECT va.voice_actor_id, c.character_id, t.role_priority
FROM (
    SELECT 'Yuki Kaji' AS actor_name, 'Eren Yeager' AS character_name, 'Attack on Titan' AS anime_title, 'Main' AS role_priority
    UNION ALL SELECT 'Yui Ishikawa', 'Mikasa Ackerman', 'Attack on Titan', 'Main'
    UNION ALL SELECT 'Marina Inoue', 'Armin Arlert', 'Attack on Titan', 'Main'
    UNION ALL SELECT 'Romi Park', 'Edward Elric', 'Fullmetal Alchemist: Brotherhood', 'Main'
    UNION ALL SELECT 'Rie Kugimiya', 'Alphonse Elric', 'Fullmetal Alchemist: Brotherhood', 'Main'
    UNION ALL SELECT 'Shinichiro Miki', 'Roy Mustang', 'Fullmetal Alchemist: Brotherhood', 'Supporting'
    UNION ALL SELECT 'Natsuki Hanae', 'Tanjiro Kamado', 'Demon Slayer: Kimetsu no Yaiba', 'Main'
    UNION ALL SELECT 'Akari Kito', 'Nezuko Kamado', 'Demon Slayer: Kimetsu no Yaiba', 'Main'
    UNION ALL SELECT 'Hiro Shimono', 'Zenitsu Agatsuma', 'Demon Slayer: Kimetsu no Yaiba', 'Main'
    UNION ALL SELECT 'Rumi Hiiragi', 'Chihiro Ogino', 'Spirited Away', 'Main'
    UNION ALL SELECT 'Miyu Irino', 'Haku', 'Spirited Away', 'Main'
    UNION ALL SELECT 'Mari Natsuki', 'Yubaba', 'Spirited Away', 'Supporting'
    UNION ALL SELECT 'Mamoru Miyano', 'Light Yagami', 'Death Note', 'Main'
    UNION ALL SELECT 'Kappei Yamaguchi', 'L', 'Death Note', 'Main'
    UNION ALL SELECT 'Shido Nakamura', 'Ryuk', 'Death Note', 'Supporting'
    UNION ALL SELECT 'Junya Enoki', 'Yuji Itadori', 'Jujutsu Kaisen', 'Main'
    UNION ALL SELECT 'Yuichi Nakamura', 'Satoru Gojo', 'Jujutsu Kaisen', 'Main'
    UNION ALL SELECT 'Yuma Uchida', 'Megumi Fushiguro', 'Jujutsu Kaisen', 'Main'
    UNION ALL SELECT 'Yui Ishikawa', 'Violet Evergarden', 'Violet Evergarden', 'Main'
    UNION ALL SELECT 'Daisuke Namikawa', 'Gilbert Bougainvillea', 'Violet Evergarden', 'Supporting'
    UNION ALL SELECT 'Takehito Koyasu', 'Claudia Hodgins', 'Violet Evergarden', 'Supporting'
    UNION ALL SELECT 'Megumi Han', 'Gon Freecss', 'Hunter x Hunter', 'Main'
    UNION ALL SELECT 'Mariya Ise', 'Killua Zoldyck', 'Hunter x Hunter', 'Main'
    UNION ALL SELECT 'Miyuki Sawashiro', 'Kurapika', 'Hunter x Hunter', 'Main'
    UNION ALL SELECT 'Mamoru Miyano', 'Rintaro Okabe', 'Steins;Gate', 'Main'
    UNION ALL SELECT 'Asami Imai', 'Kurisu Makise', 'Steins;Gate', 'Main'
    UNION ALL SELECT 'Kana Hanazawa', 'Mayuri Shiina', 'Steins;Gate', 'Main'
) AS t
JOIN Voice_Actor va ON va.name = t.actor_name COLLATE utf8mb4_0900_ai_ci
JOIN Anime a        ON a.title = t.anime_title COLLATE utf8mb4_0900_ai_ci
JOIN `Character` c  ON c.name = t.character_name COLLATE utf8mb4_0900_ai_ci AND c.anime_id = a.anime_id;


-- ------------------------------------------------------------
-- 10b. EXTRA CATALOGUE (anime list added from Anime_List.txt)
--      The first group was written from general knowledge, not looked up title
--      by title: please spot-check studios, years and voice actors.
--      The last group (Failure Frame, Sweet Reincarnation, Pseudo Harem, ATRI,
--      Tougen Anki, Wistoria, Shinobi no Ittoki) was checked against online sources.
--      * poster_url / image_url are NULL (the site shows its fallback picture
--        / initials); fill them with UPDATE statements or the Edit button.
--      * Characters without a voice actor have no Voice row on purpose.
--      * New studios: founded_year values are approximate.
-- ------------------------------------------------------------

INSERT INTO Studio (name, founded_year) VALUES
('Eight Bit', 2008),
('Lay-duce', 2012),
('Seven Arcs', 2005),
('Doga Kobo', 2006),
('Tezuka Productions', 1968),
('Bug Films', 2012),
('Shin-Ei Animation', 1976),
('CoMix Wave Films', 2007),
('AIC Build', 2007),
('Nexus', 2012),
('Project No.9', 2008),
('C2C', 2016),
('feel.', 2005),
('Pine Jam', 2015),
('SynergySP', 2018),
('NOMAD', 2018),
('TROYCA', 2014),
('Studio Hibari', 2022),
('Actas', 1998);

INSERT INTO Anime (title, release_type, release_year, synopsis, poster_url, studio_id, admin_id)
SELECT t.title, t.release_type, t.release_year, t.synopsis, t.poster_url, st.studio_id, @seed_admin
FROM (
    SELECT 'One Piece' AS title, 'TV' AS release_type, 1999 AS release_year, 'A boy whose body stretches like rubber sails the seas with his pirate crew in search of the ultimate treasure, the One Piece.' AS synopsis, 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21-ELSYx3yMPcKM.jpg' AS poster_url, 'Toei Animation' AS studio_name
    UNION ALL SELECT 'That Time I Got Reincarnated as a Slime', 'TV', 2018, 'A man killed in Tokyo is reborn as a slime in another world and slowly builds a nation of monsters and humans.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx101280-tDxCVJm714nt.jpg', 'Eight Bit'
    UNION ALL SELECT 'Your Lie in April', 'TV', 2014, 'A former piano prodigy who can no longer hear his own playing meets a free-spirited violinist who changes his life.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20665-TLgkL8T8IRFd.png', 'A-1 Pictures'
    UNION ALL SELECT 'Classroom of the Elite', 'TV', 2017, 'At an elite school that ranks students by merit, a quiet boy hides his true ability as class rivalries grow.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx98659-WNyPLIZDpGGY.jpg', 'Lerche'
    UNION ALL SELECT 'Bleach', 'TV', 2004, 'A teenager who can see ghosts gains the powers of a Soul Reaper and protects the living from evil spirits.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx269-d2GmRkJbMopq.png', 'Studio Pierrot'
    UNION ALL SELECT 'Black Clover', 'TV', 2017, 'Born without magic in a world where everyone has it, an orphan vows to become the Wizard King.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx97940-fyh8o7gNbha0.png', 'Studio Pierrot'
    UNION ALL SELECT 'My Hero Academia', 'TV', 2016, 'A boy born without powers inherits the strongest hero''s ability and trains at a school for heroes.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21459-nYh85uj2Fuwr.jpg', 'Studio Bones'
    UNION ALL SELECT 'Assassination Classroom', 'TV', 2015, 'A class of misfit students is tasked with killing their tentacled alien teacher before he destroys the Earth.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20755-dWrhs569YGUO.jpg', 'Lerche'
    UNION ALL SELECT 'Fire Force', 'TV', 2019, 'In a city where people burst into flames, a young fire soldier joins a special brigade to uncover the truth behind the infernals.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx105310-2PKUvoaA6fTn.jpg', 'David Production'
    UNION ALL SELECT 'Angel Beats!', 'TV', 2010, 'In an afterlife school, a boy with no memories joins a rebel group fighting against God and a mysterious girl called Angel.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx6547-SYexAn5aFyss.png', 'P.A. Works'
    UNION ALL SELECT 'UQ Holder!', 'TV', 2017, 'A boy who dreams of becoming strong joins a group of immortals and learns the secret of his own body.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/nx21855-4Dpxr8GQ4BKy.jpg', 'Lay-duce'
    UNION ALL SELECT 'The Wise Man''s Grandchild', 'TV', 2019, 'A reincarnated man raised by a legendary sage uses overwhelming magic and fails completely at living an ordinary life.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx100112-eExFpnYG2QAK.jpg', 'Silver Link'
    UNION ALL SELECT 'Naruto', 'TV', 2002, 'A lonely young ninja who carries a powerful beast inside him dreams of becoming the leader of his village.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20-dE6UHbFFg1A5.jpg', 'Studio Pierrot'
    UNION ALL SELECT 'Dragon Ball', 'TV', 1986, 'A young martial artist with a monkey tail searches for seven magic orbs that can grant any wish.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx223-scE5uJfXqqj8.png', 'Toei Animation'
    UNION ALL SELECT 'Blue Lock', 'TV', 2022, 'Japan''s best strikers are locked in a facility where only one will survive to become the ego-driven striker the national team needs.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx137822-U8naszP96vzC.png', 'Eight Bit'
    UNION ALL SELECT 'Love, Chunibyo & Other Delusions', 'TV', 2012, 'A boy who wants to leave his embarrassing delusional phase behind is pulled back in by a girl who still lives in a fantasy world.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx14741-CGXEIeUe2roA.jpg', 'Kyoto Animation'
    UNION ALL SELECT 'One Punch Man', 'TV', 2015, 'A hero who can defeat any enemy with a single punch struggles to find a worthy opponent and a sense of purpose.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21087-B5DHjqZ3kW4b.jpg', 'Madhouse'
    UNION ALL SELECT 'Magi: The Labyrinth of Magic', 'TV', 2012, 'A young boy with a magic flute and a street thief set out to conquer dungeons and uncover the truth about the world.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx14513-HuUdrFFYftA7.jpg', 'A-1 Pictures'
    UNION ALL SELECT 'Made in Abyss', 'TV', 2017, 'A young girl and a robot boy descend into a vast and deadly pit to find her missing mother.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx97986-TQ7dCgbS3y5s.jpg', 'Kinema Citrus'
    UNION ALL SELECT 'Tonikaku Kawaii', 'TV', 2020, 'A boy proposes to a mysterious girl who agrees to marry him on the spot, and the two begin a sweet married life.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx116267-Eo1biPBTlL4i.jpg', 'Seven Arcs'
    UNION ALL SELECT 'Soredemo Ayumu wa Yosetekuru', 'TV', 2022, 'A boy who is a bit too good at shogi gets teased relentlessly by the cute girl next to him in the shogi club.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx128223-TOQovu2MXr8k.jpg', 'Doga Kobo'
    UNION ALL SELECT 'Chainsaw Man', 'TV', 2022, 'A poor young man merges with his chainsaw devil dog and becomes a devil hunter for a government agency.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx127230-DdP4vAdssLoz.png', 'MAPPA'
    UNION ALL SELECT 'Tokyo Revengers', 'TV', 2021, 'A man who learns his girlfriend has died travels twelve years into the past to save her from a gang.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx120120-cWDmnmeEntSe.jpg', 'Liden Films'
    UNION ALL SELECT 'The Quintessential Quintuplets', 'TV', 2019, 'A poor high schooler becomes the tutor of five beautiful sisters who all hate studying.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx103572-cchriAdH95cQ.png', 'Tezuka Productions'
    UNION ALL SELECT 'Erased', 'TV', 2016, 'A man who can rewind time is sent back eighteen years to stop the kidnapping that ruined his childhood.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21234-XmqW39aQ9o7O.jpg', 'A-1 Pictures'
    UNION ALL SELECT 'Spy x Family', 'TV', 2022, 'A spy builds a fake family with a telepathic girl and an assassin wife, each hiding their real identity.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx140960-Kb6R5nYQfjmP.jpg', 'Wit Studio'
    UNION ALL SELECT 'Fruits Basket', 'TV', 2019, 'An orphan taken in by a family cursed to turn into zodiac animals helps them find healing.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx120-Z5i1sw1xboQP.jpg', 'TMS Entertainment'
    UNION ALL SELECT 'Mob Psycho 100', 'TV', 2016, 'A middle schooler with powerful psychic abilities tries to live a normal life and keep his emotions under control.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21507-6YUSbh2m0N1p.jpg', 'Studio Bones'
    UNION ALL SELECT 'My Teen Romantic Comedy SNAFU', 'TV', 2013, 'A cynical loner is forced into a service club with two equally difficult classmates.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx14813-3mNvcKNEQcDs.jpg', 'Brain''s Base'
    UNION ALL SELECT 'Horimiya', 'TV', 2021, 'Two classmates discover each other''s hidden sides outside of school and slowly fall for each other.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx124080-3i22mRVPBS0T.jpg', 'CloverWorks'
    UNION ALL SELECT 'Beyond the Boundary', 'TV', 2013, 'A half-youmu boy and a spirit-hunting girl with a cursed blood power become entangled in a battle against dangerous monsters.', 'https://cdn.myanimelist.net/images/anime/3/85468l.jpg', 'Kyoto Animation'
    UNION ALL SELECT 'Yamada-kun and the Seven Witches', 'TV', 2015, 'A delinquent and a top student find they can swap bodies by kissing and discover a hidden club of witches.', 'https://cdn.myanimelist.net/images/anime/2/73700l.jpg', 'Liden Films'
    UNION ALL SELECT 'Zom 100: Bucket List of the Dead', 'TV', 2023, 'After a zombie outbreak frees him from his soul-crushing job, a man writes a bucket list of 100 things to do before he turns.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx159831-cJUNqCqzuApc.png', 'Bug Films'
    UNION ALL SELECT 'Mashle: Magic and Muscles', 'TV', 2023, 'In a world of magic, a boy with no magic powers enrolls in a magic academy and relies on pure muscle.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx151801-XxVf22Le6C8o.png', 'A-1 Pictures'
    UNION ALL SELECT 'KonoSuba: God''s Blessing on This Wonderful World!', 'TV', 2016, 'A shut-in who dies a silly death is sent to a fantasy world where his party of misfits constantly makes things worse.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21202-mPOr80AEjUcZ.png', 'Studio Deen'
    UNION ALL SELECT 'Teasing Master Takagi-san', 'TV', 2018, 'A boy tries to beat the girl who sits next to him at her own teasing games, never quite managing to.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx99468-XayCplkIL3Gf.png', 'Shin-Ei Animation'
    UNION ALL SELECT 'Dr. Stone', 'TV', 2019, 'After the world is turned to stone for thousands of years, a genius boy rebuilds civilization with science.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx105333-GybuoSoOZfpH.jpg', 'TMS Entertainment'
    UNION ALL SELECT 'Your Name.', 'Movie', 2016, 'A country girl and a Tokyo boy mysteriously swap bodies and discover a connection across time.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21519-SUo3ZQuCbYhJ.png', 'CoMix Wave Films'
    UNION ALL SELECT 'Weathering with You', 'Movie', 2019, 'A runaway boy meets a girl who can control the weather during a record rainy season in Tokyo.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx106286-5COcpd0J9VbL.png', 'CoMix Wave Films'
    UNION ALL SELECT 'Fairy Tail', 'TV', 2009, 'A fire-breathing wizard and his friends take on jobs together at the rowdy Fairy Tail guild.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/b6702-KI4qgSMyI8Pm.png', 'A-1 Pictures'
    UNION ALL SELECT 'Date A Live', 'TV', 2013, 'A boy must make powerful spirits fall in love with him in order to seal their destructive powers.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx15583-Sxd2J4RJdRhj.jpg', 'AIC Build'
    UNION ALL SELECT 'Kaguya-sama: Love Is War', 'TV', 2019, 'Two brilliant students refuse to confess first and wage elaborate mind games to make the other do it.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx101921-ufrjLzhSz7L1.jpg', 'A-1 Pictures'
    UNION ALL SELECT 'Sword Art Online', 'TV', 2012, 'Players trapped in a virtual reality game must clear all one hundred floors to escape alive.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx11757-SxYDUzdr9rh2.jpg', 'A-1 Pictures'
    UNION ALL SELECT 'Haikyu!!', 'TV', 2014, 'A short boy with big volleyball dreams joins a high school team alongside a gifted but hostile rival setter.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20464-ooZUyBe4ptp9.png', 'Production I.G'
    UNION ALL SELECT 'Code Geass: Lelouch of the Rebellion', 'TV', 2006, 'An exiled prince gains the power to command anyone and leads a rebellion against the empire that conquered Japan.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx1575-hsmWM2ydNm1m.jpg', 'Bandai Namco Filmworks'
    UNION ALL SELECT 'Rent-a-Girlfriend', 'TV', 2020, 'After a breakup, a college student rents a girlfriend and finds his lies spiral out of control.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx113813-SnljeXpU3Pw7.jpg', 'TMS Entertainment'
    UNION ALL SELECT 'No Game No Life', 'TV', 2014, 'Two genius gamer siblings are summoned to a world where every conflict is decided by games.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/b19815-sEOQ9yQaPKlk.jpg', 'Madhouse'
    UNION ALL SELECT 'The Seven Deadly Sins', 'TV', 2014, 'A princess seeks the legendary knights known as the Seven Deadly Sins to save her kingdom.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20789-Ma5ouSYPkru9.jpg', 'A-1 Pictures'
    UNION ALL SELECT 'Food Wars!: Shokugeki no Soma', 'TV', 2015, 'A boy with big culinary dreams enters an elite cooking academy where students settle disputes in cooking duels.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21691-9RejHe6U6vLK.jpg', 'J.C.Staff'
    UNION ALL SELECT 'Charlotte', 'TV', 2015, 'A boy with the power to take over other people''s bodies is forced into a school for students with special abilities.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20997-axVYrsIfjtYJ.jpg', 'P.A. Works'
    UNION ALL SELECT 'A Silent Voice', 'Movie', 2016, 'A former bully seeks redemption by reconnecting with the deaf girl he once tormented.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20954-sYRfE5jQRtSB.jpg', 'Kyoto Animation'
    UNION ALL SELECT 'The Eminence in Shadow', 'TV', 2022, 'A boy obsessed with being a hidden mastermind reincarnates and builds a secret organization that is far more real than he knows.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx130298-YMdcKHytpWNH.jpg', 'Nexus'
    UNION ALL SELECT 'Re:ZERO -Starting Life in Another World-', 'TV', 2016, 'A shut-in is summoned to another world where he can return from death, but only by reliving painful loops.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21355-wRVUrGxpvIQQ.jpg', 'White Fox'
    UNION ALL SELECT 'Overlord', 'TV', 2015, 'A player stuck in his favourite game as an undead sorcerer king decides to conquer the new world his guild has become.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20832-vUNm5zrYWifc.jpg', 'Madhouse'
    UNION ALL SELECT '86 -Eighty Six-', 'TV', 2021, 'In a war fought by unmanned drones, a girl commander connects with the unseen soldiers who are forced to fight on the front line.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx116589-KawXHB6sApFt.jpg', 'A-1 Pictures'
    UNION ALL SELECT 'Tokyo Ghoul', 'TV', 2014, 'After an encounter with a ghoul, a student becomes half-ghoul and struggles to survive between two worlds.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/b20605-k665mVkSug8D.jpg', 'Studio Pierrot'
    UNION ALL SELECT 'The Angel Next Door Spoils Me Rotten', 'TV', 2023, 'A boy starts looking after his school''s idol-like neighbour, and she slowly begins to care for him in return.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx143338-zhyDVYgEzsm5.png', 'Project No.9'
    UNION ALL SELECT 'Masamune-kun''s Revenge', 'TV', 2017, 'A boy who was once cruelly rejected works hard to make the girl who hurt him fall in love, then break her heart.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/nx21857-haPDVD7DKDpg.jpg', 'Silver Link'
    UNION ALL SELECT 'The World''s Finest Assassin Gets Reincarnated in Another World as an Aristocrat', 'TV', 2021, 'The world''s greatest assassin is reborn as a noble in a fantasy world and decides to use his skills to create a better life.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx129898-FRUzDtPhRigt.jpg', 'Silver Link'
    UNION ALL SELECT 'Oshi no Ko', 'TV', 2023, 'A doctor reborn as the son of his favourite idol uncovers the dark side of the entertainment industry.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx150672-WqmmwZ4nMzAy.png', 'Doga Kobo'
    UNION ALL SELECT 'The Misfit of Demon King Academy', 'TV', 2020, 'The reincarnated demon king who was too powerful in his past life enrolls in a school where he is judged a failure.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx112301-f88Fs2es4pSr.jpg', 'Silver Link'
    UNION ALL SELECT 'Kuroko''s Basketball', 'TV', 2012, 'A shadow-like player with no presence teams up with a passionate ace to take his school to the top of high school basketball.', 'https://cdn.myanimelist.net/images/anime/11/50453l.jpg', 'Production I.G'
    UNION ALL SELECT 'Nisekoi: False Love', 'TV', 2014, 'Two teenagers from rival families are forced to pretend to be lovers in order to prevent a gang war.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx18897-G2Fx2ZACsXBU.jpg', 'Shaft'
    UNION ALL SELECT 'Shikimori''s Not Just a Cutie', 'TV', 2022, 'A clumsy boy discovers that his sweet girlfriend becomes suddenly cool and heroic when he is in danger.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx127911-qfJDzUt0qCna.jpg', 'Doga Kobo'
    UNION ALL SELECT 'My Dress-Up Darling', 'TV', 2022, 'A boy who loves making hina dolls is asked by a popular classmate to help her cosplay as her favourite character.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx132405-qP7FQYGmNI3d.jpg', 'CloverWorks'
    UNION ALL SELECT 'Mushoku Tensei: Jobless Reincarnation', 'TV', 2021, 'A jobless man killed in his thirties is reborn in a magical world and decides to live his second life with no regrets.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx108465-1ANspF1EWyFx.jpg', 'Studio Bind'
    UNION ALL SELECT 'Rascal Does Not Dream of Bunny Girl Senpai', 'TV', 2018, 'A high schooler meets a girl dressed as a bunny whom nobody else can see, and learns about the strange Puberty Syndrome.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx101291-wfEdgPqtfU0l.jpg', 'CloverWorks'
    UNION ALL SELECT 'The Pet Girl of Sakurasou', 'TV', 2012, 'A boy forced to live in a dorm for oddball geniuses is put in charge of taking care of a famous artist.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx13759-xNf0gJK4Axt2.jpg', 'J.C.Staff'
    UNION ALL SELECT 'Wotakoi: Love Is Hard for Otaku', 'TV', 2018, 'Two office workers who hide their otaku hobbies start dating and learn to live with each other''s passions.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/nx99578-oO5KChtfhzln.png', 'A-1 Pictures'
    UNION ALL SELECT 'Wandering Witch: The Journey of Elaina', 'TV', 2020, 'A young witch travels the world, meeting people and writing about her adventures.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx112609-hBCbnYlEHluz.jpg', 'C2C'
    UNION ALL SELECT 'BOFURI: I Don''t Want to Get Hurt, so I''ll Max Out My Defense', 'TV', 2020, 'A girl who puts all her points into defense in a VR game becomes unexpectedly invincible.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx106479-JmPk1F5ubMtm.png', 'Silver Link'
    UNION ALL SELECT 'Goblin Slayer', 'TV', 2018, 'A lone adventurer who hates goblins spends his life hunting them down after they killed his family.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx101165-v5NwPXWPFDuD.jpg', 'White Fox'
    UNION ALL SELECT 'My Little Sister Can''t Be This Cute', 'TV', 2010, 'A boy discovers that his younger sister, who has always been cold to him, is secretly an otaku.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx8769-Lat76qlOwdBN.jpg', 'AIC Build'
    UNION ALL SELECT 'The Irregular at Magic High School', 'TV', 2014, 'A brother and sister enroll in a magic academy where she is the star pupil and he is considered a failure.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20458-tGh343Ew10yU.jpg', 'Madhouse'
    UNION ALL SELECT 'Higehiro', 'TV', 2021, 'A man takes in a runaway schoolgirl in exchange for housework and finds an unexpected family.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx114232-2rm50ZD1cQgP.jpg', 'Project No.9'
    UNION ALL SELECT 'Solo Leveling', 'TV', 2024, 'The weakest hunter in the world gains the ability to level up and becomes the strongest.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx151807-it355ZgzquUd.png', 'A-1 Pictures'
    UNION ALL SELECT 'Tsuki ga Kirei', 'TV', 2017, 'Two shy middle school students slowly grow closer and begin a gentle first relationship.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx98202-H6RtsIMZPALF.png', 'feel.'
    UNION ALL SELECT 'K-On!', 'TV', 2009, 'Four girls join the light music club to save it from disbanding and become a band.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx5680-r3AI3Cwfv0Aq.png', 'Kyoto Animation'
    UNION ALL SELECT 'Kaiju No. 8', 'TV', 2024, 'A 32-year-old cleaner who dreams of joining a monster-fighting force transforms into a kaiju and must hide his identity.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx153288-25FBfFJzEQ5O.jpg', 'Production I.G'
    UNION ALL SELECT 'Lycoris Recoil', 'TV', 2022, 'Two young agents of a secret organization work at a cafe in Tokyo while protecting the peace in the shadows.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx143270-rfkyiYXhek5w.jpg', 'A-1 Pictures'
    UNION ALL SELECT 'Onimai: I''m Now Your Sister!', 'TV', 2023, 'A shut-in gamer is turned into a girl by his sister''s experiment and must go to school as one.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx147864-EBt29GeJ6G2P.png', 'Studio Bind'
    UNION ALL SELECT 'Arifureta: From Commonplace to World''s Strongest', 'TV', 2019, 'A boy summoned with his class to another world is betrayed and fights his way out of the labyrinth.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx100668-DvOn5bMOt4cy.jpg', 'White Fox'
    UNION ALL SELECT 'Bocchi the Rock!', 'TV', 2022, 'A shy girl who dreams of being in a band joins a group of musicians and tries to overcome her anxiety.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx130003-HTDmeL4RGeJ4.png', 'CloverWorks'
    UNION ALL SELECT 'Wind Breaker', 'TV', 2024, 'A delinquent who wants to be the strongest finds a place among the people who protect a town.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx163270-wboZJp0ybwVK.jpg', 'CloverWorks'
    UNION ALL SELECT 'A Condition Called Love', 'TV', 2024, 'A shy girl who has never fallen in love meets a quiet boy, and her heart changes.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx165855-uJ0Hq5EFUlz8.jpg', 'CloverWorks'
    UNION ALL SELECT 'Kakegurui', 'TV', 2017, 'A gambling-obsessed transfer student enters a prestigious academy where status is determined by gambling.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/medium/b98314-TSJykxVwCCQN.jpg', 'MAPPA'
    UNION ALL SELECT 'Dan Da Dan', 'TV', 2024, 'A girl who believes in ghosts and a boy who believes in aliens each try to prove the other wrong, and both turn out to be right.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx171018-60q1B6GK2Ghb.jpg', 'Science SARU'
    UNION ALL SELECT 'Frieren: Beyond Journey''s End', 'TV', 2023, 'After defeating the Demon King, an elf mage reflects on the brief time she spent with her party and sets out on a new journey.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx154587-qQTzQnEJJ3oB.jpg', 'Madhouse'
    UNION ALL SELECT 'Death Parade', 'TV', 2015, 'In a bar between life and death, an arbiter judges human souls through twisted games.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/nx20931-bktYqOcxPERi.jpg', 'Madhouse'
    UNION ALL SELECT 'The Genius Prince''s Guide to Raising a Nation Out of Debt', 'TV', 2020, 'A prince who would rather sell his country is forced to save it from bankruptcy with schemes.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx129190-UnaPbNhTCTOR.jpg', 'Studio Bind'
    UNION ALL SELECT 'Darling in the FranXX', 'TV', 2018, 'Young pilots are tasked with piloting giant robots in pairs, in a world where kids are the only ones who can defend humanity.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/nx99423-8MBxtwCeHf8B.png', 'Studio Trigger'
    UNION ALL SELECT 'Is It Wrong to Try to Pick Up Girls in a Dungeon?', 'TV', 2015, 'A boy who wants to meet girls in a dungeon is accepted into a goddess''s familia and sets out to become strong.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx20920-MTREwZOG4BAD.jpg', 'J.C.Staff'
    UNION ALL SELECT 'Blue Exorcist', 'TV', 2011, 'The son of Satan decides to become an exorcist to defeat his own father.', 'https://cdn.myanimelist.net/images/anime/10/75195l.jpg', 'A-1 Pictures'
    UNION ALL SELECT 'The Rising of the Shield Hero', 'TV', 2019, 'A boy summoned to another world as the Shield Hero is betrayed and sets out with a slave girl to fight evil.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx99263-LcazQwdlWzMy.jpg', 'Kinema Citrus'
    UNION ALL SELECT 'Girls Band Cry', 'TV', 2024, 'A girl who ran away from home to Tokyo becomes a rock singer for a new band.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx164212-eKh15LQxkTEx.jpg', 'Toei Animation'
    UNION ALL SELECT 'Anohana: The Flower We Saw That Day', 'TV', 2011, 'Years after a childhood friend dies, her ghost appears to a boy and asks him to make her wish come true.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx9989-hImMg6kCMm6I.jpg', 'A-1 Pictures'
    UNION ALL SELECT 'Kubo Won''t Let Me Be Invisible', 'TV', 2023, 'A boy who tries to be invisible is always spotted by a quiet girl who loves to tease him.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx148969-3vPgXpMpQvba.jpg', 'Pine Jam'
    UNION ALL SELECT 'The Dangers in My Heart', 'TV', 2023, 'A boy who daydreams about dark thoughts falls for the popular girl in class and slowly learns she is not who he thought.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx153152-Xnwmx7wuoIWV.jpg', 'Shin-Ei Animation'
    UNION ALL SELECT 'The Detective Is Already Dead', 'TV', 2021, 'A boy dragged into the world of a detective must carry on alone after her death.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx128712-AlVwHbrugvj6.jpg', 'Doga Kobo'
    UNION ALL SELECT 'Campfire Cooking in Another World with My Absurd Skill', 'TV', 2023, 'A man in another world cooks delicious meals with his online shopping skill and befriends a legendary wolf.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx156067-Jovklss4VWIx.jpg', 'MAPPA'
    UNION ALL SELECT 'Reincarnated as a Sword', 'TV', 2022, 'A man is reborn as a talking sword and is picked up by a catgirl who wants to protect her village.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx139587-rbZVcigCRtHY.jpg', 'C2C'
    UNION ALL SELECT 'Failure Frame', 'TV', 2024, 'A boy summoned to another world with his classmates is branded a failure for his weak status-ailment skills, is banished to a deadly dungeon, and discovers his abilities are abnormally powerful.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx173694-XcwGOMBxboOO.png', 'Seven Arcs'
    UNION ALL SELECT 'Sweet Reincarnation', 'TV', 2023, 'A nine-year-old heir who is also the reincarnation of an unfulfilled pastry chef uses his new magic to defend his village and finally bake the perfect apple pie.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx153339-u8i4Sc28U6En.jpg', 'SynergySP'
    UNION ALL SELECT 'Pseudo Harem', 'TV', 2024, 'A drama-club boy who dreams of a manga-style harem is surprised when a junior who likes him uses her acting skills to play every girl in it.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx163623-pzR6vIHoJh0b.jpg', 'NOMAD'
    UNION ALL SELECT 'ATRI: My Dear Moments', 'TV', 2024, 'In a near future where rising seas have swallowed much of the world, a boy salvages a sleeping robot girl named Atri who insists on serving him.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx154963-Ju6Ey3P5YHs2.jpg', 'TROYCA'
    UNION ALL SELECT 'Tougen Anki', 'TV', 2025, 'A boy who learns he has Oni blood after an attack by the Momotaro, who hunt Oni, enrolls at an academy to control his power and avenge his adoptive father.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx177474-oHil1yLWldfl.jpg', 'Studio Hibari'
    UNION ALL SELECT 'Wistoria: Wand and Sword', 'TV', 2025, 'A boy who cannot use magic enrolls in a magic academy and fights with a sword in order to keep a promise to his childhood friend.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx174576-tpKcHG0eO6CS.jpg', 'Actas'
    UNION ALL SELECT 'Shinobi no Ittoki', 'TV', 2022, 'An ordinary boy learns he is the heir of the Iga ninja clan and is sent to a ninja school where he must work out which classmates are trying to kill him.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx145604-FQ8gN4CPaiui.jpg', 'TROYCA'
) AS t
JOIN Studio st ON st.name = t.studio_name COLLATE utf8mb4_0900_ai_ci;

INSERT INTO Anime_Genre (anime_id, genre_id)
SELECT a.anime_id, g.genre_id
FROM (
    SELECT 'One Piece' AS title, 'Action' AS genre_name
    UNION ALL SELECT 'One Piece', 'Adventure'
    UNION ALL SELECT 'One Piece', 'Fantasy'
    UNION ALL SELECT 'One Piece', 'Shounen'
    UNION ALL SELECT 'That Time I Got Reincarnated as a Slime', 'Action'
    UNION ALL SELECT 'That Time I Got Reincarnated as a Slime', 'Comedy'
    UNION ALL SELECT 'That Time I Got Reincarnated as a Slime', 'Fantasy'
    UNION ALL SELECT 'That Time I Got Reincarnated as a Slime', 'Isekai'
    UNION ALL SELECT 'Your Lie in April', 'Drama'
    UNION ALL SELECT 'Your Lie in April', 'Music'
    UNION ALL SELECT 'Your Lie in April', 'Romance'
    UNION ALL SELECT 'Your Lie in April', 'School'
    UNION ALL SELECT 'Classroom of the Elite', 'Drama'
    UNION ALL SELECT 'Classroom of the Elite', 'Psychological'
    UNION ALL SELECT 'Classroom of the Elite', 'School'
    UNION ALL SELECT 'Bleach', 'Action'
    UNION ALL SELECT 'Bleach', 'Demons'
    UNION ALL SELECT 'Bleach', 'Shounen'
    UNION ALL SELECT 'Bleach', 'Supernatural'
    UNION ALL SELECT 'Black Clover', 'Action'
    UNION ALL SELECT 'Black Clover', 'Fantasy'
    UNION ALL SELECT 'Black Clover', 'Magic'
    UNION ALL SELECT 'Black Clover', 'Shounen'
    UNION ALL SELECT 'My Hero Academia', 'Action'
    UNION ALL SELECT 'My Hero Academia', 'School'
    UNION ALL SELECT 'My Hero Academia', 'Shounen'
    UNION ALL SELECT 'My Hero Academia', 'Super Power'
    UNION ALL SELECT 'Assassination Classroom', 'Action'
    UNION ALL SELECT 'Assassination Classroom', 'Comedy'
    UNION ALL SELECT 'Assassination Classroom', 'School'
    UNION ALL SELECT 'Assassination Classroom', 'Shounen'
    UNION ALL SELECT 'Fire Force', 'Action'
    UNION ALL SELECT 'Fire Force', 'Fantasy'
    UNION ALL SELECT 'Fire Force', 'Shounen'
    UNION ALL SELECT 'Fire Force', 'Supernatural'
    UNION ALL SELECT 'Angel Beats!', 'Comedy'
    UNION ALL SELECT 'Angel Beats!', 'Drama'
    UNION ALL SELECT 'Angel Beats!', 'School'
    UNION ALL SELECT 'Angel Beats!', 'Supernatural'
    UNION ALL SELECT 'UQ Holder!', 'Action'
    UNION ALL SELECT 'UQ Holder!', 'Fantasy'
    UNION ALL SELECT 'UQ Holder!', 'Shounen'
    UNION ALL SELECT 'UQ Holder!', 'Supernatural'
    UNION ALL SELECT 'The Wise Man''s Grandchild', 'Action'
    UNION ALL SELECT 'The Wise Man''s Grandchild', 'Fantasy'
    UNION ALL SELECT 'The Wise Man''s Grandchild', 'Isekai'
    UNION ALL SELECT 'The Wise Man''s Grandchild', 'Magic'
    UNION ALL SELECT 'Naruto', 'Action'
    UNION ALL SELECT 'Naruto', 'Adventure'
    UNION ALL SELECT 'Naruto', 'Martial Arts'
    UNION ALL SELECT 'Naruto', 'Shounen'
    UNION ALL SELECT 'Dragon Ball', 'Action'
    UNION ALL SELECT 'Dragon Ball', 'Adventure'
    UNION ALL SELECT 'Dragon Ball', 'Martial Arts'
    UNION ALL SELECT 'Dragon Ball', 'Shounen'
    UNION ALL SELECT 'Blue Lock', 'Drama'
    UNION ALL SELECT 'Blue Lock', 'School'
    UNION ALL SELECT 'Blue Lock', 'Sports'
    UNION ALL SELECT 'Blue Lock', 'Shounen'
    UNION ALL SELECT 'Love, Chunibyo & Other Delusions', 'Comedy'
    UNION ALL SELECT 'Love, Chunibyo & Other Delusions', 'Romance'
    UNION ALL SELECT 'Love, Chunibyo & Other Delusions', 'School'
    UNION ALL SELECT 'Love, Chunibyo & Other Delusions', 'Slice of Life'
    UNION ALL SELECT 'One Punch Man', 'Action'
    UNION ALL SELECT 'One Punch Man', 'Comedy'
    UNION ALL SELECT 'One Punch Man', 'Seinen'
    UNION ALL SELECT 'One Punch Man', 'Super Power'
    UNION ALL SELECT 'Magi: The Labyrinth of Magic', 'Action'
    UNION ALL SELECT 'Magi: The Labyrinth of Magic', 'Adventure'
    UNION ALL SELECT 'Magi: The Labyrinth of Magic', 'Fantasy'
    UNION ALL SELECT 'Magi: The Labyrinth of Magic', 'Magic'
    UNION ALL SELECT 'Made in Abyss', 'Adventure'
    UNION ALL SELECT 'Made in Abyss', 'Drama'
    UNION ALL SELECT 'Made in Abyss', 'Fantasy'
    UNION ALL SELECT 'Made in Abyss', 'Mystery'
    UNION ALL SELECT 'Tonikaku Kawaii', 'Comedy'
    UNION ALL SELECT 'Tonikaku Kawaii', 'Romance'
    UNION ALL SELECT 'Tonikaku Kawaii', 'Slice of Life'
    UNION ALL SELECT 'Soredemo Ayumu wa Yosetekuru', 'Comedy'
    UNION ALL SELECT 'Soredemo Ayumu wa Yosetekuru', 'Romance'
    UNION ALL SELECT 'Soredemo Ayumu wa Yosetekuru', 'School'
    UNION ALL SELECT 'Soredemo Ayumu wa Yosetekuru', 'Slice of Life'
    UNION ALL SELECT 'Chainsaw Man', 'Action'
    UNION ALL SELECT 'Chainsaw Man', 'Demons'
    UNION ALL SELECT 'Chainsaw Man', 'Horror'
    UNION ALL SELECT 'Chainsaw Man', 'Supernatural'
    UNION ALL SELECT 'Tokyo Revengers', 'Action'
    UNION ALL SELECT 'Tokyo Revengers', 'Drama'
    UNION ALL SELECT 'Tokyo Revengers', 'School'
    UNION ALL SELECT 'Tokyo Revengers', 'Supernatural'
    UNION ALL SELECT 'The Quintessential Quintuplets', 'Comedy'
    UNION ALL SELECT 'The Quintessential Quintuplets', 'Romance'
    UNION ALL SELECT 'The Quintessential Quintuplets', 'School'
    UNION ALL SELECT 'Erased', 'Drama'
    UNION ALL SELECT 'Erased', 'Mystery'
    UNION ALL SELECT 'Erased', 'Supernatural'
    UNION ALL SELECT 'Erased', 'Thriller'
    UNION ALL SELECT 'Spy x Family', 'Action'
    UNION ALL SELECT 'Spy x Family', 'Comedy'
    UNION ALL SELECT 'Spy x Family', 'Slice of Life'
    UNION ALL SELECT 'Fruits Basket', 'Comedy'
    UNION ALL SELECT 'Fruits Basket', 'Drama'
    UNION ALL SELECT 'Fruits Basket', 'Romance'
    UNION ALL SELECT 'Fruits Basket', 'Shoujo'
    UNION ALL SELECT 'Mob Psycho 100', 'Action'
    UNION ALL SELECT 'Mob Psycho 100', 'Comedy'
    UNION ALL SELECT 'Mob Psycho 100', 'Supernatural'
    UNION ALL SELECT 'My Teen Romantic Comedy SNAFU', 'Comedy'
    UNION ALL SELECT 'My Teen Romantic Comedy SNAFU', 'Drama'
    UNION ALL SELECT 'My Teen Romantic Comedy SNAFU', 'Romance'
    UNION ALL SELECT 'My Teen Romantic Comedy SNAFU', 'School'
    UNION ALL SELECT 'Horimiya', 'Comedy'
    UNION ALL SELECT 'Horimiya', 'Romance'
    UNION ALL SELECT 'Horimiya', 'School'
    UNION ALL SELECT 'Horimiya', 'Slice of Life'
    UNION ALL SELECT 'Beyond the Boundary', 'Action'
    UNION ALL SELECT 'Beyond the Boundary', 'Drama'
    UNION ALL SELECT 'Beyond the Boundary', 'Fantasy'
    UNION ALL SELECT 'Beyond the Boundary', 'Supernatural'
    UNION ALL SELECT 'Yamada-kun and the Seven Witches', 'Comedy'
    UNION ALL SELECT 'Yamada-kun and the Seven Witches', 'Romance'
    UNION ALL SELECT 'Yamada-kun and the Seven Witches', 'School'
    UNION ALL SELECT 'Yamada-kun and the Seven Witches', 'Supernatural'
    UNION ALL SELECT 'Zom 100: Bucket List of the Dead', 'Action'
    UNION ALL SELECT 'Zom 100: Bucket List of the Dead', 'Comedy'
    UNION ALL SELECT 'Zom 100: Bucket List of the Dead', 'Horror'
    UNION ALL SELECT 'Zom 100: Bucket List of the Dead', 'Seinen'
    UNION ALL SELECT 'Mashle: Magic and Muscles', 'Action'
    UNION ALL SELECT 'Mashle: Magic and Muscles', 'Comedy'
    UNION ALL SELECT 'Mashle: Magic and Muscles', 'Fantasy'
    UNION ALL SELECT 'Mashle: Magic and Muscles', 'Magic'
    UNION ALL SELECT 'KonoSuba: God''s Blessing on This Wonderful World!', 'Adventure'
    UNION ALL SELECT 'KonoSuba: God''s Blessing on This Wonderful World!', 'Comedy'
    UNION ALL SELECT 'KonoSuba: God''s Blessing on This Wonderful World!', 'Fantasy'
    UNION ALL SELECT 'KonoSuba: God''s Blessing on This Wonderful World!', 'Isekai'
    UNION ALL SELECT 'Teasing Master Takagi-san', 'Comedy'
    UNION ALL SELECT 'Teasing Master Takagi-san', 'Romance'
    UNION ALL SELECT 'Teasing Master Takagi-san', 'School'
    UNION ALL SELECT 'Teasing Master Takagi-san', 'Slice of Life'
    UNION ALL SELECT 'Dr. Stone', 'Adventure'
    UNION ALL SELECT 'Dr. Stone', 'Comedy'
    UNION ALL SELECT 'Dr. Stone', 'Sci-Fi'
    UNION ALL SELECT 'Dr. Stone', 'Shounen'
    UNION ALL SELECT 'Your Name.', 'Drama'
    UNION ALL SELECT 'Your Name.', 'Romance'
    UNION ALL SELECT 'Your Name.', 'School'
    UNION ALL SELECT 'Your Name.', 'Supernatural'
    UNION ALL SELECT 'Weathering with You', 'Drama'
    UNION ALL SELECT 'Weathering with You', 'Fantasy'
    UNION ALL SELECT 'Weathering with You', 'Romance'
    UNION ALL SELECT 'Weathering with You', 'Supernatural'
    UNION ALL SELECT 'Fairy Tail', 'Action'
    UNION ALL SELECT 'Fairy Tail', 'Adventure'
    UNION ALL SELECT 'Fairy Tail', 'Fantasy'
    UNION ALL SELECT 'Fairy Tail', 'Shounen'
    UNION ALL SELECT 'Date A Live', 'Action'
    UNION ALL SELECT 'Date A Live', 'Comedy'
    UNION ALL SELECT 'Date A Live', 'Romance'
    UNION ALL SELECT 'Date A Live', 'Sci-Fi'
    UNION ALL SELECT 'Kaguya-sama: Love Is War', 'Comedy'
    UNION ALL SELECT 'Kaguya-sama: Love Is War', 'Psychological'
    UNION ALL SELECT 'Kaguya-sama: Love Is War', 'Romance'
    UNION ALL SELECT 'Kaguya-sama: Love Is War', 'School'
    UNION ALL SELECT 'Sword Art Online', 'Action'
    UNION ALL SELECT 'Sword Art Online', 'Adventure'
    UNION ALL SELECT 'Sword Art Online', 'Fantasy'
    UNION ALL SELECT 'Sword Art Online', 'Romance'
    UNION ALL SELECT 'Haikyu!!', 'Comedy'
    UNION ALL SELECT 'Haikyu!!', 'School'
    UNION ALL SELECT 'Haikyu!!', 'Shounen'
    UNION ALL SELECT 'Haikyu!!', 'Sports'
    UNION ALL SELECT 'Code Geass: Lelouch of the Rebellion', 'Action'
    UNION ALL SELECT 'Code Geass: Lelouch of the Rebellion', 'Drama'
    UNION ALL SELECT 'Code Geass: Lelouch of the Rebellion', 'Mecha'
    UNION ALL SELECT 'Code Geass: Lelouch of the Rebellion', 'Military'
    UNION ALL SELECT 'Rent-a-Girlfriend', 'Comedy'
    UNION ALL SELECT 'Rent-a-Girlfriend', 'Romance'
    UNION ALL SELECT 'Rent-a-Girlfriend', 'School'
    UNION ALL SELECT 'No Game No Life', 'Adventure'
    UNION ALL SELECT 'No Game No Life', 'Comedy'
    UNION ALL SELECT 'No Game No Life', 'Fantasy'
    UNION ALL SELECT 'No Game No Life', 'Isekai'
    UNION ALL SELECT 'The Seven Deadly Sins', 'Action'
    UNION ALL SELECT 'The Seven Deadly Sins', 'Adventure'
    UNION ALL SELECT 'The Seven Deadly Sins', 'Fantasy'
    UNION ALL SELECT 'The Seven Deadly Sins', 'Magic'
    UNION ALL SELECT 'Food Wars!: Shokugeki no Soma', 'Comedy'
    UNION ALL SELECT 'Food Wars!: Shokugeki no Soma', 'School'
    UNION ALL SELECT 'Food Wars!: Shokugeki no Soma', 'Seinen'
    UNION ALL SELECT 'Food Wars!: Shokugeki no Soma', 'Slice of Life'
    UNION ALL SELECT 'Charlotte', 'Comedy'
    UNION ALL SELECT 'Charlotte', 'Drama'
    UNION ALL SELECT 'Charlotte', 'School'
    UNION ALL SELECT 'Charlotte', 'Supernatural'
    UNION ALL SELECT 'A Silent Voice', 'Drama'
    UNION ALL SELECT 'A Silent Voice', 'Romance'
    UNION ALL SELECT 'A Silent Voice', 'School'
    UNION ALL SELECT 'A Silent Voice', 'Slice of Life'
    UNION ALL SELECT 'The Eminence in Shadow', 'Action'
    UNION ALL SELECT 'The Eminence in Shadow', 'Comedy'
    UNION ALL SELECT 'The Eminence in Shadow', 'Fantasy'
    UNION ALL SELECT 'The Eminence in Shadow', 'Isekai'
    UNION ALL SELECT 'Re:ZERO -Starting Life in Another World-', 'Drama'
    UNION ALL SELECT 'Re:ZERO -Starting Life in Another World-', 'Fantasy'
    UNION ALL SELECT 'Re:ZERO -Starting Life in Another World-', 'Isekai'
    UNION ALL SELECT 'Re:ZERO -Starting Life in Another World-', 'Thriller'
    UNION ALL SELECT 'Overlord', 'Action'
    UNION ALL SELECT 'Overlord', 'Fantasy'
    UNION ALL SELECT 'Overlord', 'Isekai'
    UNION ALL SELECT 'Overlord', 'Supernatural'
    UNION ALL SELECT '86 -Eighty Six-', 'Action'
    UNION ALL SELECT '86 -Eighty Six-', 'Drama'
    UNION ALL SELECT '86 -Eighty Six-', 'Mecha'
    UNION ALL SELECT '86 -Eighty Six-', 'Military'
    UNION ALL SELECT 'Tokyo Ghoul', 'Action'
    UNION ALL SELECT 'Tokyo Ghoul', 'Horror'
    UNION ALL SELECT 'Tokyo Ghoul', 'Seinen'
    UNION ALL SELECT 'Tokyo Ghoul', 'Supernatural'
    UNION ALL SELECT 'The Angel Next Door Spoils Me Rotten', 'Comedy'
    UNION ALL SELECT 'The Angel Next Door Spoils Me Rotten', 'Romance'
    UNION ALL SELECT 'The Angel Next Door Spoils Me Rotten', 'School'
    UNION ALL SELECT 'The Angel Next Door Spoils Me Rotten', 'Slice of Life'
    UNION ALL SELECT 'Masamune-kun''s Revenge', 'Comedy'
    UNION ALL SELECT 'Masamune-kun''s Revenge', 'Romance'
    UNION ALL SELECT 'Masamune-kun''s Revenge', 'School'
    UNION ALL SELECT 'The World''s Finest Assassin Gets Reincarnated in Another World as an Aristocrat', 'Action'
    UNION ALL SELECT 'The World''s Finest Assassin Gets Reincarnated in Another World as an Aristocrat', 'Fantasy'
    UNION ALL SELECT 'The World''s Finest Assassin Gets Reincarnated in Another World as an Aristocrat', 'Isekai'
    UNION ALL SELECT 'Oshi no Ko', 'Drama'
    UNION ALL SELECT 'Oshi no Ko', 'Mystery'
    UNION ALL SELECT 'Oshi no Ko', 'Supernatural'
    UNION ALL SELECT 'The Misfit of Demon King Academy', 'Action'
    UNION ALL SELECT 'The Misfit of Demon King Academy', 'Demons'
    UNION ALL SELECT 'The Misfit of Demon King Academy', 'Fantasy'
    UNION ALL SELECT 'The Misfit of Demon King Academy', 'School'
    UNION ALL SELECT 'Kuroko''s Basketball', 'Comedy'
    UNION ALL SELECT 'Kuroko''s Basketball', 'School'
    UNION ALL SELECT 'Kuroko''s Basketball', 'Shounen'
    UNION ALL SELECT 'Kuroko''s Basketball', 'Sports'
    UNION ALL SELECT 'Nisekoi: False Love', 'Comedy'
    UNION ALL SELECT 'Nisekoi: False Love', 'Romance'
    UNION ALL SELECT 'Nisekoi: False Love', 'School'
    UNION ALL SELECT 'Nisekoi: False Love', 'Shounen'
    UNION ALL SELECT 'Shikimori''s Not Just a Cutie', 'Comedy'
    UNION ALL SELECT 'Shikimori''s Not Just a Cutie', 'Romance'
    UNION ALL SELECT 'Shikimori''s Not Just a Cutie', 'School'
    UNION ALL SELECT 'Shikimori''s Not Just a Cutie', 'Slice of Life'
    UNION ALL SELECT 'My Dress-Up Darling', 'Comedy'
    UNION ALL SELECT 'My Dress-Up Darling', 'Romance'
    UNION ALL SELECT 'My Dress-Up Darling', 'School'
    UNION ALL SELECT 'My Dress-Up Darling', 'Slice of Life'
    UNION ALL SELECT 'Mushoku Tensei: Jobless Reincarnation', 'Adventure'
    UNION ALL SELECT 'Mushoku Tensei: Jobless Reincarnation', 'Drama'
    UNION ALL SELECT 'Mushoku Tensei: Jobless Reincarnation', 'Fantasy'
    UNION ALL SELECT 'Mushoku Tensei: Jobless Reincarnation', 'Isekai'
    UNION ALL SELECT 'Rascal Does Not Dream of Bunny Girl Senpai', 'Comedy'
    UNION ALL SELECT 'Rascal Does Not Dream of Bunny Girl Senpai', 'Drama'
    UNION ALL SELECT 'Rascal Does Not Dream of Bunny Girl Senpai', 'Romance'
    UNION ALL SELECT 'Rascal Does Not Dream of Bunny Girl Senpai', 'Supernatural'
    UNION ALL SELECT 'The Pet Girl of Sakurasou', 'Comedy'
    UNION ALL SELECT 'The Pet Girl of Sakurasou', 'Drama'
    UNION ALL SELECT 'The Pet Girl of Sakurasou', 'Romance'
    UNION ALL SELECT 'The Pet Girl of Sakurasou', 'School'
    UNION ALL SELECT 'Wotakoi: Love Is Hard for Otaku', 'Comedy'
    UNION ALL SELECT 'Wotakoi: Love Is Hard for Otaku', 'Romance'
    UNION ALL SELECT 'Wotakoi: Love Is Hard for Otaku', 'Slice of Life'
    UNION ALL SELECT 'Wandering Witch: The Journey of Elaina', 'Adventure'
    UNION ALL SELECT 'Wandering Witch: The Journey of Elaina', 'Fantasy'
    UNION ALL SELECT 'Wandering Witch: The Journey of Elaina', 'Magic'
    UNION ALL SELECT 'BOFURI: I Don''t Want to Get Hurt, so I''ll Max Out My Defense', 'Adventure'
    UNION ALL SELECT 'BOFURI: I Don''t Want to Get Hurt, so I''ll Max Out My Defense', 'Comedy'
    UNION ALL SELECT 'BOFURI: I Don''t Want to Get Hurt, so I''ll Max Out My Defense', 'Fantasy'
    UNION ALL SELECT 'BOFURI: I Don''t Want to Get Hurt, so I''ll Max Out My Defense', 'Isekai'
    UNION ALL SELECT 'Goblin Slayer', 'Action'
    UNION ALL SELECT 'Goblin Slayer', 'Fantasy'
    UNION ALL SELECT 'Goblin Slayer', 'Horror'
    UNION ALL SELECT 'My Little Sister Can''t Be This Cute', 'Comedy'
    UNION ALL SELECT 'My Little Sister Can''t Be This Cute', 'Romance'
    UNION ALL SELECT 'My Little Sister Can''t Be This Cute', 'School'
    UNION ALL SELECT 'The Irregular at Magic High School', 'Action'
    UNION ALL SELECT 'The Irregular at Magic High School', 'Magic'
    UNION ALL SELECT 'The Irregular at Magic High School', 'School'
    UNION ALL SELECT 'The Irregular at Magic High School', 'Sci-Fi'
    UNION ALL SELECT 'Higehiro', 'Comedy'
    UNION ALL SELECT 'Higehiro', 'Drama'
    UNION ALL SELECT 'Higehiro', 'Romance'
    UNION ALL SELECT 'Higehiro', 'Slice of Life'
    UNION ALL SELECT 'Solo Leveling', 'Action'
    UNION ALL SELECT 'Solo Leveling', 'Fantasy'
    UNION ALL SELECT 'Solo Leveling', 'Supernatural'
    UNION ALL SELECT 'Tsuki ga Kirei', 'Drama'
    UNION ALL SELECT 'Tsuki ga Kirei', 'Romance'
    UNION ALL SELECT 'Tsuki ga Kirei', 'School'
    UNION ALL SELECT 'Tsuki ga Kirei', 'Slice of Life'
    UNION ALL SELECT 'K-On!', 'Comedy'
    UNION ALL SELECT 'K-On!', 'Music'
    UNION ALL SELECT 'K-On!', 'School'
    UNION ALL SELECT 'K-On!', 'Slice of Life'
    UNION ALL SELECT 'Kaiju No. 8', 'Action'
    UNION ALL SELECT 'Kaiju No. 8', 'Sci-Fi'
    UNION ALL SELECT 'Kaiju No. 8', 'Seinen'
    UNION ALL SELECT 'Kaiju No. 8', 'Supernatural'
    UNION ALL SELECT 'Lycoris Recoil', 'Action'
    UNION ALL SELECT 'Lycoris Recoil', 'Comedy'
    UNION ALL SELECT 'Lycoris Recoil', 'Slice of Life'
    UNION ALL SELECT 'Onimai: I''m Now Your Sister!', 'Comedy'
    UNION ALL SELECT 'Onimai: I''m Now Your Sister!', 'Slice of Life'
    UNION ALL SELECT 'Arifureta: From Commonplace to World''s Strongest', 'Action'
    UNION ALL SELECT 'Arifureta: From Commonplace to World''s Strongest', 'Adventure'
    UNION ALL SELECT 'Arifureta: From Commonplace to World''s Strongest', 'Fantasy'
    UNION ALL SELECT 'Arifureta: From Commonplace to World''s Strongest', 'Isekai'
    UNION ALL SELECT 'Bocchi the Rock!', 'Comedy'
    UNION ALL SELECT 'Bocchi the Rock!', 'Music'
    UNION ALL SELECT 'Bocchi the Rock!', 'School'
    UNION ALL SELECT 'Bocchi the Rock!', 'Slice of Life'
    UNION ALL SELECT 'Wind Breaker', 'Action'
    UNION ALL SELECT 'Wind Breaker', 'Drama'
    UNION ALL SELECT 'Wind Breaker', 'School'
    UNION ALL SELECT 'A Condition Called Love', 'Comedy'
    UNION ALL SELECT 'A Condition Called Love', 'Romance'
    UNION ALL SELECT 'A Condition Called Love', 'School'
    UNION ALL SELECT 'A Condition Called Love', 'Slice of Life'
    UNION ALL SELECT 'Kakegurui', 'Drama'
    UNION ALL SELECT 'Kakegurui', 'Psychological'
    UNION ALL SELECT 'Kakegurui', 'School'
    UNION ALL SELECT 'Kakegurui', 'Thriller'
    UNION ALL SELECT 'Dan Da Dan', 'Action'
    UNION ALL SELECT 'Dan Da Dan', 'Comedy'
    UNION ALL SELECT 'Dan Da Dan', 'Romance'
    UNION ALL SELECT 'Dan Da Dan', 'Supernatural'
    UNION ALL SELECT 'Frieren: Beyond Journey''s End', 'Adventure'
    UNION ALL SELECT 'Frieren: Beyond Journey''s End', 'Drama'
    UNION ALL SELECT 'Frieren: Beyond Journey''s End', 'Fantasy'
    UNION ALL SELECT 'Death Parade', 'Drama'
    UNION ALL SELECT 'Death Parade', 'Mystery'
    UNION ALL SELECT 'Death Parade', 'Psychological'
    UNION ALL SELECT 'Death Parade', 'Supernatural'
    UNION ALL SELECT 'The Genius Prince''s Guide to Raising a Nation Out of Debt', 'Comedy'
    UNION ALL SELECT 'The Genius Prince''s Guide to Raising a Nation Out of Debt', 'Fantasy'
    UNION ALL SELECT 'The Genius Prince''s Guide to Raising a Nation Out of Debt', 'Historical'
    UNION ALL SELECT 'Darling in the FranXX', 'Action'
    UNION ALL SELECT 'Darling in the FranXX', 'Drama'
    UNION ALL SELECT 'Darling in the FranXX', 'Mecha'
    UNION ALL SELECT 'Darling in the FranXX', 'Romance'
    UNION ALL SELECT 'Is It Wrong to Try to Pick Up Girls in a Dungeon?', 'Action'
    UNION ALL SELECT 'Is It Wrong to Try to Pick Up Girls in a Dungeon?', 'Adventure'
    UNION ALL SELECT 'Is It Wrong to Try to Pick Up Girls in a Dungeon?', 'Comedy'
    UNION ALL SELECT 'Is It Wrong to Try to Pick Up Girls in a Dungeon?', 'Fantasy'
    UNION ALL SELECT 'Blue Exorcist', 'Action'
    UNION ALL SELECT 'Blue Exorcist', 'Demons'
    UNION ALL SELECT 'Blue Exorcist', 'Fantasy'
    UNION ALL SELECT 'Blue Exorcist', 'Shounen'
    UNION ALL SELECT 'The Rising of the Shield Hero', 'Action'
    UNION ALL SELECT 'The Rising of the Shield Hero', 'Adventure'
    UNION ALL SELECT 'The Rising of the Shield Hero', 'Fantasy'
    UNION ALL SELECT 'The Rising of the Shield Hero', 'Isekai'
    UNION ALL SELECT 'Girls Band Cry', 'Drama'
    UNION ALL SELECT 'Girls Band Cry', 'Music'
    UNION ALL SELECT 'Girls Band Cry', 'Slice of Life'
    UNION ALL SELECT 'Anohana: The Flower We Saw That Day', 'Drama'
    UNION ALL SELECT 'Anohana: The Flower We Saw That Day', 'Slice of Life'
    UNION ALL SELECT 'Anohana: The Flower We Saw That Day', 'Supernatural'
    UNION ALL SELECT 'Kubo Won''t Let Me Be Invisible', 'Comedy'
    UNION ALL SELECT 'Kubo Won''t Let Me Be Invisible', 'Romance'
    UNION ALL SELECT 'Kubo Won''t Let Me Be Invisible', 'School'
    UNION ALL SELECT 'The Dangers in My Heart', 'Comedy'
    UNION ALL SELECT 'The Dangers in My Heart', 'Romance'
    UNION ALL SELECT 'The Dangers in My Heart', 'School'
    UNION ALL SELECT 'The Detective Is Already Dead', 'Comedy'
    UNION ALL SELECT 'The Detective Is Already Dead', 'Drama'
    UNION ALL SELECT 'The Detective Is Already Dead', 'Mystery'
    UNION ALL SELECT 'Campfire Cooking in Another World with My Absurd Skill', 'Adventure'
    UNION ALL SELECT 'Campfire Cooking in Another World with My Absurd Skill', 'Fantasy'
    UNION ALL SELECT 'Campfire Cooking in Another World with My Absurd Skill', 'Isekai'
    UNION ALL SELECT 'Reincarnated as a Sword', 'Action'
    UNION ALL SELECT 'Reincarnated as a Sword', 'Adventure'
    UNION ALL SELECT 'Reincarnated as a Sword', 'Fantasy'
    UNION ALL SELECT 'Reincarnated as a Sword', 'Isekai'
    UNION ALL SELECT 'Failure Frame', 'Action'
    UNION ALL SELECT 'Failure Frame', 'Fantasy'
    UNION ALL SELECT 'Failure Frame', 'Isekai'
    UNION ALL SELECT 'Sweet Reincarnation', 'Fantasy'
    UNION ALL SELECT 'Sweet Reincarnation', 'Isekai'
    UNION ALL SELECT 'Sweet Reincarnation', 'Slice of Life'
    UNION ALL SELECT 'Pseudo Harem', 'Comedy'
    UNION ALL SELECT 'Pseudo Harem', 'Romance'
    UNION ALL SELECT 'Pseudo Harem', 'School'
    UNION ALL SELECT 'ATRI: My Dear Moments', 'Drama'
    UNION ALL SELECT 'ATRI: My Dear Moments', 'Romance'
    UNION ALL SELECT 'ATRI: My Dear Moments', 'Sci-Fi'
    UNION ALL SELECT 'ATRI: My Dear Moments', 'Slice of Life'
    UNION ALL SELECT 'Tougen Anki', 'Action'
    UNION ALL SELECT 'Tougen Anki', 'Demons'
    UNION ALL SELECT 'Tougen Anki', 'Supernatural'
    UNION ALL SELECT 'Wistoria: Wand and Sword', 'Action'
    UNION ALL SELECT 'Wistoria: Wand and Sword', 'Adventure'
    UNION ALL SELECT 'Wistoria: Wand and Sword', 'Fantasy'
    UNION ALL SELECT 'Wistoria: Wand and Sword', 'Magic'
    UNION ALL SELECT 'Wistoria: Wand and Sword', 'School'
    UNION ALL SELECT 'Shinobi no Ittoki', 'Action'
    UNION ALL SELECT 'Shinobi no Ittoki', 'Comedy'
    UNION ALL SELECT 'Shinobi no Ittoki', 'School'
) AS t
JOIN Anime a ON a.title = t.title COLLATE utf8mb4_0900_ai_ci
JOIN Genre g ON g.genre_name = t.genre_name COLLATE utf8mb4_0900_ai_ci;

INSERT INTO Voice_Actor (name, language, agency, image_url)
VALUES
('Mayumi Tanaka', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95075-1qD4TeW1ON92.png'),
('Kazuya Nakai', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95123-54LrTiD9kGwY.jpg'),
('Akemi Okamura', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95076-itRGy8F3x5Em.png'),
('Hiroaki Hirata', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95125-NeFFiJupoDVj.png'),
('Miho Okasaki', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n127666-kJTHGXxNtzKU.png'),
('Makoto Furukawa', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n112635-ORlGvRvgf5Nq.png'),
('Risa Taneda', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n111135-YDoccfWAq2ky.jpg'),
('Ayane Sakura', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n106622-yemj6ymLz4lY.png'),
('Shouya Chiba', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n119672-2CrLoxBEYTMk.jpg'),
('Ai Kayano', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n105765-DDK94me8axVv.png'),
('Minami Tsuda', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n106492-9DRvAekKdhDq.png'),
('Masakazu Morita', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95205-5P3tKe3eTG9n.jpg'),
('Fumiko Orikasa', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95152-X9K5ciNGSX35.jpg'),
('Yuki Matsuoka', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95073-HIjUyhssrxGs.png'),
('Noriaki Sugiyama', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95016-03m7lAUZBMDv.png'),
('Gakuto Kajiwara', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n123286-TfHayiK4hqbk.png'),
('Nobunaga Shimazaki', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n105989-96etzH1dLNug.jpg'),
('Daiki Yamashita', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n116971-KDHjlYPO4HrS.png'),
('Nobuhiko Okamoto', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95270-LqNIF238L59u.png'),
('Jun Fukuyama', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95086-cwKYmhOFNtH5.png'),
('Kaito Ishikawa', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n115156-ngYfqBazlxYQ.png'),
('Kensho Ono', 'Japanese', 'Agency not listed', NULL),
('Hiroshi Kamiya', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95118-oOElrn1aSaiC.png'),
('Junko Takeuchi', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95015-QwI9K4FRe4Cq.png'),
('Chie Nakamura', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95300-84lMPsAHkPP3.png'),
('Kazuhiko Inoue', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95021-9qAoAn6GNZ3S.png'),
('Masako Nozawa', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95557-5a2nnIBK05ul.png'),
('Hiromi Tsuru', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/95354-Ds90swc530OH.jpg'),
('Kohei Miyauchi', 'Japanese', 'Agency not listed', NULL),
('Kazuyuki Okitsu', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n102288-xqcBKreDyZYN.png'),
('Chris Lee', 'Japanese', 'Agency not listed', NULL),
('Maaya Uchida', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n108639-LLrR4WptCh5s.png'),
('Sumire Uesaka', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n109441-6y5vZS0FDE18.jpg'),
('Aoi Yuuki', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n101686-PTd0lQZMsmcv.png'),
('Miyu Tomita', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n119518-vZN7TPy12iuu.png'),
('Kikunosuke Toya', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n284463-w0qcBQXvlz3Z.png'),
('Ai Fairouz', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n133625-YpEgKD7flV2S.jpg'),
('Tomori Kusunoki', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n124923-SQtqIQeicb7f.png'),
('Shogo Sakata', 'Japanese', 'Agency not listed', NULL),
('Yuki Shin', 'Japanese', 'Agency not listed', NULL),
('Yoshitsugu Matsuoka', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n106817-mioGQjbTWWQ6.png'),
('Takuya Eguchi', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n102695-dGzsJkor0KMj.jpg'),
('Atsumi Tanezaki', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n112215-kfABGD8W2YSJ.jpg'),
('Saori Hayami', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95869-qCQ0EaWpq1QT.png'),
('Manaka Iwami', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n121821-tQSkHZEuB3XH.png'),
('Setsuo Ito', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n119798-MB7zfSYLR5ZM.jpg'),
('Takahiro Sakurai', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95079-MdbWTLxPUvFf.jpg'),
('Nao Toyama', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n106184-rFA0sHFJrbk4.png'),
('Haruka Tomatsu', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95890-pDWHkOm4ncq0.png'),
('Koki Uchiyama', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n96764-yJWGrhjanDJQ.png'),
('Shuichi Ikeda', 'Japanese', 'Agency not listed', NULL),
('Chiaki Kobayashi', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n133507-oT1bd4Gax1Qg.jpg'),
('Jun Fukushima', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n105094-Udz3lBFTZa5W.png'),
('Sora Amamiya', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n116517-xjN5V1jMc443.jpg'),
('Rie Takahashi', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n119331-5dPuMCxu4RWf.jpg'),
('Yuki Takada', 'Japanese', 'Agency not listed', NULL),
('Yusuke Kobayashi', 'Japanese', 'Agency not listed', NULL),
('Ryunosuke Kamiki', 'Japanese', 'Agency not listed', NULL),
('Mone Kamishiraishi', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n121515-RA4atoxdBxD1.jpg'),
('Masami Nagasawa', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n101329-pgUq3x00yTou.jpg'),
('Kotaro Daigo', 'Japanese', 'Agency not listed', NULL),
('Nana Mori', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n139712-3OBdRT3ezViU.png'),
('Shun Oguri', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/398.jpg'),
('Tetsuya Kakihara', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95167-wjIShzThRTlS.png'),
('Aya Hirano', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95004-qWQQHGzY3wqr.png'),
('Sayaka Ohara', 'Japanese', 'Agency not listed', NULL),
('Aoi Koga', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n123268-zIZLjZ5Xfbk4.png'),
('Konomi Kohara', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n121961-TaMewK1taQm6.png'),
('Ayumu Murase', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n110919-zz5dq39kyzNC.png'),
('Yukana', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95140-sFp0uedEmZ9f.png'),
('Shun Horie', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n119869-mUUrORIQBlnB.png'),
('Tatsuhisa Suzuki', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95735-xssSe5BRSkaq.jpg'),
('Seiichiro Yamashita', 'Japanese', 'Agency not listed', NULL),
('Inori Minase', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n106297-DUyxkSjS9pEK.jpg'),
('Yumi Hara', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n107016-5zuMmFy8rzor.png'),
('Satoshi Hino', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95245-prBoWpg0HaGX.jpg'),
('Hiromi Konno', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95056-QAsT1PIBuIh3.jpg'),
('Soma Saito', 'Japanese', 'Agency not listed', NULL),
('Kensuke Sato', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n106133-4tm6PaftW91h.png'),
('Yuki Ono', 'Japanese', 'Agency not listed', NULL),
('Tomokazu Sugita', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95002-nDIvHaynicEg.png'),
('Yumi Uchiyama', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n106784-reDoHBLWxi7J.jpg'),
('Asami Seto', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n106787-ojpoY7XEGYgc.jpg'),
('Tomoyo Kurosawa', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n106661-xn3K6nAx2ijO.jpg'),
('Kaori Ishihara', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n105217-PyXOw2omIHuJ.png'),
('Yui Ogura', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n105981-CDMPx1Q79Aum.png'),
('Mikako Komatsu', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n105071-Hcj0X2gcliPq.png'),
('Ryohei Kimura', 'Japanese', 'Agency not listed', NULL),
('Ayana Taketatsu', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n101996-PcY5iaq5LHgd.png'),
('Taito Ban', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n151336-Z9ZnITPdVRaW.png'),
('Aki Toyosaki', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95599-XDGiluZB7IXL.png'),
('Yoko Hikasa', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n102263-aaPZtNXVUljW.jpg'),
('Satomi Sato', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n101560-YN8w6EZZtIhb.jpg'),
('Minako Kotobuki', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n101634-IiPW117K0ybp.png'),
('Masaya Fukunishi', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n175016-ehNBIRIxCScY.png'),
('Reina Ueda', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n118602-C4bNcnyEhDTu.jpg'),
('Shion Wakayama', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n148220-Tj3U7jdXZehG.png'),
('Yoshino Aoyama', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n118475-19IqPJRpa08T.png'),
('Sayumi Suzushiro', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n126963-GnhNcLWFeKmy.png'),
('Saku Mizuno', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n213951-EQGfRStCAJ2Q.jpg'),
('Ikumi Hayama', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n105065-h1ysNglouHXs.png'),
('Kana Ichinose', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n124390-03LHel2XSFel.png'),
('Yoshimasa Hosoya', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n100626-bH8eZ0wv3HYX.jpg'),
('Kenjiro Tsuda', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95591-WQGdD3ubbeoq.jpg'),
('Rina Hidaka', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n100250-L8WsoaLevibT.jpg'),
('Ryota Suzuki', 'Japanese', 'Agency not listed', NULL),
('Saki Miyashita', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n126572-cKEcC3iuTkkc.jpg'),
('Ayami Tsukui', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n161899-6YOx4Hzpl6TT.png'),
('Ami Koshimizu', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95070-klkIfKz1VItS.png'),
('Kaede Hondo', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n119416-7RC2mPKDKydB.jpg'),
('Natsumi Fujiwara', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n119740-EEZ5DErQhOht.png'),
('Mai Narumi', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n188879-KYmEkvtVjpOt.png'),
('Junichi Suwabe', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95095-DvSjTQnqcgXP.png'),
('Hikaru Akao', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/125016-9SF1zgrhUeZg.jpg'),
('Minami Takahashi', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n117003-UucaZmQjVSV7.png'),
('Kazuki Ura', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n220465-BUFqCWqdHyLo.png'),
('Koutaro Nishiyama', 'Japanese', 'Agency not listed', NULL),
('Kohei Amasaki', 'Japanese', 'Agency not listed', NULL),
('Akira Sekine', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n119155-DCKagRHcI95J.png'),
('Satomi Amano', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n137669-DnmLHSYs3wFf.png'),
('Masaaki Mizunaka', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n126794-tZzYeLEQbsrj.png'),
('Ryota Ohsaka', 'Japanese', 'Agency not listed', NULL),
('Katsuyuki Konishi', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95020-uOJO2IlwpcX0.png'),
('Haruka Shiraishi', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n112629-U0y9a5Z9ogfk.png'),
('Kikuko Inoue', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95195-nLvtZl5sCK0D.png');

INSERT INTO `Character` (name, role_type, image_url, anime_id)
SELECT t.character_name, t.role_type, t.image_url, a.anime_id
FROM (
    SELECT 'Monkey D. Luffy' AS character_name, 'Protagonist' AS role_type, 'https://s4.anilist.co/file/anilistcdn/character/large/b40-MNypXsxSRb1R.png' AS image_url, 'One Piece' AS anime_title
    UNION ALL SELECT 'Roronoa Zoro', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b62-S7oAeA9WInjV.png', 'One Piece'
    UNION ALL SELECT 'Nami', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b723-vp5hPptgnNEC.png', 'One Piece'
    UNION ALL SELECT 'Sanji', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b305-6lisPmHtCnLT.png', 'One Piece'
    UNION ALL SELECT 'Rimuru Tempest', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b123962-eL9yGV0NLMF7.png', 'That Time I Got Reincarnated as a Slime'
    UNION ALL SELECT 'Benimaru', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b128038-VgVcqf6NDGJ5.png', 'That Time I Got Reincarnated as a Slime'
    UNION ALL SELECT 'Shuna', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b128040-QOhtFHgfOT5O.png', 'That Time I Got Reincarnated as a Slime'
    UNION ALL SELECT 'Kousei Arima', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b69407-eyIvpsFPeARS.png', 'Your Lie in April'
    UNION ALL SELECT 'Kaori Miyazono', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b69411-lxM0FRvWHqlv.png', 'Your Lie in April'
    UNION ALL SELECT 'Tsubaki Sawabe', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/69409-lq7MFPFTwmBu.png', 'Your Lie in April'
    UNION ALL SELECT 'Kiyotaka Ayanokouji', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b123212-ewZgUQr9vvEM.png', 'Classroom of the Elite'
    UNION ALL SELECT 'Suzune Horikita', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b123213-jUfrGBXfW7BL.png', 'Classroom of the Elite'
    UNION ALL SELECT 'Kikyou Kushida', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b123214-Ym9cldopi3yR.png', 'Classroom of the Elite'
    UNION ALL SELECT 'Ichigo Kurosaki', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b5-a7bkJgjhhigE.png', 'Bleach'
    UNION ALL SELECT 'Rukia Kuchiki', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b6-25WoBeWMZXBc.png', 'Bleach'
    UNION ALL SELECT 'Orihime Inoue', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b7-JdR4betokDjR.jpg', 'Bleach'
    UNION ALL SELECT 'Uryu Ishida', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b564-a6LJitrjSfKC.jpg', 'Bleach'
    UNION ALL SELECT 'Asta', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b123285-tKijiuQErDS0.png', 'Black Clover'
    UNION ALL SELECT 'Yuno', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b123284-w6kIFYnTclMd.png', 'Black Clover'
    UNION ALL SELECT 'Noelle Silva', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b123283-7nJHtKha0LSm.png', 'Black Clover'
    UNION ALL SELECT 'Izuku Midoriya', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b89028-8w1I9o1ISHMg.png', 'My Hero Academia'
    UNION ALL SELECT 'Katsuki Bakugo', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b88892-bdOha3lNcaN6.png', 'My Hero Academia'
    UNION ALL SELECT 'Ochaco Uraraka', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b89221-gSF2a4gPbG4m.png', 'My Hero Academia'
    UNION ALL SELECT 'Shoto Todoroki', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b89220-KNBwaVFAR8FD.png', 'My Hero Academia'
    UNION ALL SELECT 'Koro-sensei', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b65643-jimrOw0RGtoB.png', 'Assassination Classroom'
    UNION ALL SELECT 'Nagisa Shiota', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b65645-nWH4mBMW5lYw.png', 'Assassination Classroom'
    UNION ALL SELECT 'Karma Akabane', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b71933-HQ1TSjlrJ8Hv.jpg', 'Assassination Classroom'
    UNION ALL SELECT 'Shinra Kusakabe', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/n120462-oSWdz2MhkbDE.png', 'Fire Force'
    UNION ALL SELECT 'Arthur Boyle', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/n130715-IYNBAHBQa14y.png', 'Fire Force'
    UNION ALL SELECT 'Maki Oze', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b130713-TgLx8rgtGpXV.png', 'Fire Force'
    UNION ALL SELECT 'Yuzuru Otonashi', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b24502-TJE8JeOERvj0.jpg', 'Angel Beats!'
    UNION ALL SELECT 'Kanade Tachibana', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b22369-zC7OgGbfO7b6.jpg', 'Angel Beats!'
    UNION ALL SELECT 'Yuri Nakamura', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b22370-pNQxFEv1K7lS.jpg', 'Angel Beats!'
    UNION ALL SELECT 'Touta Konoe', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/88839-BdE6bE7RwL90.png', 'UQ Holder!'
    UNION ALL SELECT 'Yukihime', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b953-bzJcvvlETj3X.jpg', 'UQ Holder!'
    UNION ALL SELECT 'Kuromaru Tokisaka', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/88843-f2RaOTddIYr5.png', 'UQ Holder!'
    UNION ALL SELECT 'Shin Wolford', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b138191-a5pX21jLduAb.jpg', 'The Wise Man''s Grandchild'
    UNION ALL SELECT 'Sicily Claude', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b138192-3ITi9SS5XXvp.jpg', 'The Wise Man''s Grandchild'
    UNION ALL SELECT 'Merlin Wolford', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b138196-yocVWTtnWnGk.png', 'The Wise Man''s Grandchild'
    UNION ALL SELECT 'Naruto Uzumaki', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b17-phjcWCkRuIhu.png', 'Naruto'
    UNION ALL SELECT 'Sasuke Uchiha', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b13-SISLEw1oAD7a.png', 'Naruto'
    UNION ALL SELECT 'Sakura Haruno', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b145-IorfpI8arxeX.png', 'Naruto'
    UNION ALL SELECT 'Kakashi Hatake', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b85-mkVBh2yjxjmx.png', 'Naruto'
    UNION ALL SELECT 'Son Goku', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/246-wsRRr6z1kii8.png', 'Dragon Ball'
    UNION ALL SELECT 'Bulma', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b678-2YCe13F0tFos.jpg', 'Dragon Ball'
    UNION ALL SELECT 'Master Roshi', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b6167-aMPt1bHf5YbV.jpg', 'Dragon Ball'
    UNION ALL SELECT 'Yoichi Isagi', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b140856-wVzKSyvU7R5B.png', 'Blue Lock'
    UNION ALL SELECT 'Meguru Bachira', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b162213-4czykzdxmWG6.png', 'Blue Lock'
    UNION ALL SELECT 'Seishiro Nagi', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b162969-WGnGyVQrFi0X.png', 'Blue Lock'
    UNION ALL SELECT 'Yuta Togashi', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b65863-blMgFqD1EnPs.png', 'Love, Chunibyo & Other Delusions'
    UNION ALL SELECT 'Rikka Takanashi', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b65865-AC0ru7cDXUgK.png', 'Love, Chunibyo & Other Delusions'
    UNION ALL SELECT 'Sanae Dekomori', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b67215-J87mEugyhVRO.png', 'Love, Chunibyo & Other Delusions'
    UNION ALL SELECT 'Saitama', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b73935-ON5d0mAcrItd.jpg', 'One Punch Man'
    UNION ALL SELECT 'Genos', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b73979-tVi9maPID881.jpg', 'One Punch Man'
    UNION ALL SELECT 'Tatsumaki', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b81929-WPVp2LQoWgkc.png', 'One Punch Man'
    UNION ALL SELECT 'Aladdin', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b41949-LaoaHJ2tJxBw.png', 'Magi: The Labyrinth of Magic'
    UNION ALL SELECT 'Alibaba Saluja', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b42501-BKURFIipvE1C.png', 'Magi: The Labyrinth of Magic'
    UNION ALL SELECT 'Morgiana', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b43121-o2KuUeEfh6AS.png', 'Magi: The Labyrinth of Magic'
    UNION ALL SELECT 'Riko', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b122443-Md7TtolADEJh.png', 'Made in Abyss'
    UNION ALL SELECT 'Reg', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b122444-9rGUpcjwygHD.png', 'Made in Abyss'
    UNION ALL SELECT 'Nanachi', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b122445-5uDu8wMy8Jxi.png', 'Made in Abyss'
    UNION ALL SELECT 'Nasa Yuzaki', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b130944-Bi9EfjnNO3LT.png', 'Tonikaku Kawaii'
    UNION ALL SELECT 'Tsukasa Tsukuyomi', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b131106-ZJOpYOpurcYS.png', 'Tonikaku Kawaii'
    UNION ALL SELECT 'Ayumu Tanaka', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b127464-LtatO4Kdqvon.jpg', 'Soredemo Ayumu wa Yosetekuru'
    UNION ALL SELECT 'Urushi Yaotome', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b127463-RSR8LH6O4byW.png', 'Soredemo Ayumu wa Yosetekuru'
    UNION ALL SELECT 'Denji', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b130102-FO1VHNnEnLlB.png', 'Chainsaw Man'
    UNION ALL SELECT 'Power', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b137079-6yLEUYR3bmpr.png', 'Chainsaw Man'
    UNION ALL SELECT 'Makima', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b137080-UHcynYNjb5ZU.png', 'Chainsaw Man'
    UNION ALL SELECT 'Aki Hayakawa', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b137081-TSrUR3mUJL6r.png', 'Chainsaw Man'
    UNION ALL SELECT 'Takemichi Hanagaki', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b145342-GSUutL83jGgI.png', 'Tokyo Revengers'
    UNION ALL SELECT 'Manjiro Sano', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b145341-CuPldCLZMvvf.png', 'Tokyo Revengers'
    UNION ALL SELECT 'Ken Ryuguji', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b145345-zyirrSsKIDCb.png', 'Tokyo Revengers'
    UNION ALL SELECT 'Futaro Uesugi', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b128063-0h9piZcxa2zt.png', 'The Quintessential Quintuplets'
    UNION ALL SELECT 'Ichika Nakano', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b126371-0KQpl80s8kXQ.png', 'The Quintessential Quintuplets'
    UNION ALL SELECT 'Nino Nakano', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b126372-DtorHRgQaYUJ.png', 'The Quintessential Quintuplets'
    UNION ALL SELECT 'Satoru Fujinuma', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b89275-xCGzh6jAGe2v.png', 'Erased'
    UNION ALL SELECT 'Kayo Hinazuki', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/89276-LjlYvXfOnjHB.jpg', 'Erased'
    UNION ALL SELECT 'Airi Katagiri', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b89355-w1xEKGHisGWE.jpg', 'Erased'
    UNION ALL SELECT 'Loid Forger', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b138101-7NCB0Md8zA6G.png', 'Spy x Family'
    UNION ALL SELECT 'Anya Forger', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b138100-4Li0tWRCa5bQ.png', 'Spy x Family'
    UNION ALL SELECT 'Yor Forger', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b138102-ZOAu9jI2d5ke.png', 'Spy x Family'
    UNION ALL SELECT 'Tohru Honda', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b207-RQ4EUdTD0K62.png', 'Fruits Basket'
    UNION ALL SELECT 'Kyo Sohma', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b209-NOAbiLvJt1QA.png', 'Fruits Basket'
    UNION ALL SELECT 'Yuki Sohma', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b208-5TmAqqh82wNe.png', 'Fruits Basket'
    UNION ALL SELECT 'Shigeo Kageyama', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b89616-dXmdOc7L6SDi.png', 'Mob Psycho 100'
    UNION ALL SELECT 'Arataka Reigen', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b89334-OPj1hCzvrt7X.png', 'Mob Psycho 100'
    UNION ALL SELECT 'Ritsu Kageyama', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b89618-iSTUyCdu1yZ8.png', 'Mob Psycho 100'
    UNION ALL SELECT 'Hachiman Hikigaya', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b67065-Dhec6tE2yWA9.png', 'My Teen Romantic Comedy SNAFU'
    UNION ALL SELECT 'Yukino Yukinoshita', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b67067-gqhgjlni0Bcf.png', 'My Teen Romantic Comedy SNAFU'
    UNION ALL SELECT 'Yui Yuigahama', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b67069-6B3xnHfJUO0F.png', 'My Teen Romantic Comedy SNAFU'
    UNION ALL SELECT 'Kyoko Hori', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b66171-o2vk3689wWFK.png', 'Horimiya'
    UNION ALL SELECT 'Izumi Miyamura', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b66173-g8eU1LGWPB8O.png', 'Horimiya'
    UNION ALL SELECT 'Toru Ishikawa', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b66961-VZV5IwKUwYfp.png', 'Horimiya'
    UNION ALL SELECT 'Akihito Kanbara', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b81757-qrft6an7FZ4F.png', 'Beyond the Boundary'
    UNION ALL SELECT 'Mirai Kuriyama', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b81751-nUEIrhRFlkKc.png', 'Beyond the Boundary'
    UNION ALL SELECT 'Hiromi Nase', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b81763-inhly5z6unnV.png', 'Beyond the Boundary'
    UNION ALL SELECT 'Ryu Yamada', 'Protagonist', 'https://media.kitsu.app/characters/images/51200/original.jpg', 'Yamada-kun and the Seven Witches'
    UNION ALL SELECT 'Urara Shiraishi', 'Main', 'https://media.kitsu.app/characters/images/51197/original.jpg', 'Yamada-kun and the Seven Witches'
    UNION ALL SELECT 'Akira Tendo', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b214584-4zsaqbOP55bf.png', 'Zom 100: Bucket List of the Dead'
    UNION ALL SELECT 'Kenichiro Ryuzaki', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b214583-akJm3W589tEd.png', 'Zom 100: Bucket List of the Dead'
    UNION ALL SELECT 'Shizuka Mikazuki', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b214582-k5Bcd0DB59ik.jpg', 'Zom 100: Bucket List of the Dead'
    UNION ALL SELECT 'Mash Burnedead', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b158734-k8FAVIyXKdW1.jpg', 'Mashle: Magic and Muscles'
    UNION ALL SELECT 'Lance Crown', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b172075-aOsZuM7D0bcW.jpg', 'Mashle: Magic and Muscles'
    UNION ALL SELECT 'Finn Ames', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b174368-tYxOTsrCDEk9.jpg', 'Mashle: Magic and Muscles'
    UNION ALL SELECT 'Kazuma Satou', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b89364-7Th8Tv1XKJtt.png', 'KonoSuba: God''s Blessing on This Wonderful World!'
    UNION ALL SELECT 'Aqua', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b89362-ibkc0eoECaW1.png', 'KonoSuba: God''s Blessing on This Wonderful World!'
    UNION ALL SELECT 'Megumin', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b89361-tq8PQQ4MmF0M.png', 'KonoSuba: God''s Blessing on This Wonderful World!'
    UNION ALL SELECT 'Darkness', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b89363-mm21Ll4NegUD.png', 'KonoSuba: God''s Blessing on This Wonderful World!'
    UNION ALL SELECT 'Nishikata', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/120799-175LQCsgpSJk.jpg', 'Teasing Master Takagi-san'
    UNION ALL SELECT 'Takagi', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/120800-fZe52KrIKqv6.jpg', 'Teasing Master Takagi-san'
    UNION ALL SELECT 'Senku Ishigami', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b124142-XUO1g7wRqkaT.png', 'Dr. Stone'
    UNION ALL SELECT 'Taiju Oki', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b124146-TeXd4r0upuIX.jpg', 'Dr. Stone'
    UNION ALL SELECT 'Tsukasa Shishio', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b124144-KOjcmhunbvYn.png', 'Dr. Stone'
    UNION ALL SELECT 'Taki Tachibana', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b121516-kuPVJLNsH5uE.png', 'Your Name.'
    UNION ALL SELECT 'Mitsuha Miyamizu', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b121514-MGI7JRluscpz.png', 'Your Name.'
    UNION ALL SELECT 'Mayu Okudera', 'Supporting', NULL, 'Your Name.'
    UNION ALL SELECT 'Hodaka Morishima', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b139709-LipsW9CYvlu1.png', 'Weathering with You'
    UNION ALL SELECT 'Hina Amano', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b139710-EnN2wXd5YeDb.png', 'Weathering with You'
    UNION ALL SELECT 'Keisuke Suga', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b139707-xeFrO3OsCoYC.jpg', 'Weathering with You'
    UNION ALL SELECT 'Natsu Dragneel', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b5187-y1OEdRu9sPN2.png', 'Fairy Tail'
    UNION ALL SELECT 'Lucy Heartfilia', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b5186-izgXf2S86K9u.png', 'Fairy Tail'
    UNION ALL SELECT 'Erza Scarlet', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b5189-GR1xdok9SFsN.jpg', 'Fairy Tail'
    UNION ALL SELECT 'Gray Fullbuster', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b4839-p2SBgjdTxHxk.png', 'Fairy Tail'
    UNION ALL SELECT 'Shido Itsuka', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b65257-fBaWJ3ymyE5m.png', 'Date A Live'
    UNION ALL SELECT 'Tohka Yatogami', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b65259-rKR5JNNWyRC0.jpg', 'Date A Live'
    UNION ALL SELECT 'Kurumi Tokisaki', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b70069-DEV7X6o2L7oG.jpg', 'Date A Live'
    UNION ALL SELECT 'Kaguya Shinomiya', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b120649-NPaWaIpWy60E.png', 'Kaguya-sama: Love Is War'
    UNION ALL SELECT 'Miyuki Shirogane', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b121101-Q8HzKP15At2d.png', 'Kaguya-sama: Love Is War'
    UNION ALL SELECT 'Chika Fujiwara', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b121103-UGLxT8utLPnq.png', 'Kaguya-sama: Love Is War'
    UNION ALL SELECT 'Kirito', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b36765-BnLbXg0Tzzh9.png', 'Sword Art Online'
    UNION ALL SELECT 'Asuna Yuuki', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b36828-j5ib0adAzGMx.png', 'Sword Art Online'
    UNION ALL SELECT 'Klein', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b36830-41SWIDvhqOo4.png', 'Sword Art Online'
    UNION ALL SELECT 'Shoyo Hinata', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b64769-WoWlCMLLgJ14.png', 'Haikyu!!'
    UNION ALL SELECT 'Tobio Kageyama', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b64771-BuCVs7B8bBdh.png', 'Haikyu!!'
    UNION ALL SELECT 'Koshi Sugawara', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b67321-cxP7NdI0JC3H.png', 'Haikyu!!'
    UNION ALL SELECT 'Lelouch Lamperouge', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b417-gVLmIJu9phcK.png', 'Code Geass: Lelouch of the Rebellion'
    UNION ALL SELECT 'Suzaku Kururugi', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b559-KRvTdc6zdCuU.jpg', 'Code Geass: Lelouch of the Rebellion'
    UNION ALL SELECT 'C.C.', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b1111-UhmlFtRFrnWa.png', 'Code Geass: Lelouch of the Rebellion'
    UNION ALL SELECT 'Kazuya Kinoshita', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b128105-gad6JuGEXPWe.png', 'Rent-a-Girlfriend'
    UNION ALL SELECT 'Chizuru Mizuhara', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b128106-zSTsuULvz6PX.png', 'Rent-a-Girlfriend'
    UNION ALL SELECT 'Mami Nanami', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b154224-7dJ09BKEnG3v.png', 'Rent-a-Girlfriend'
    UNION ALL SELECT 'Sora', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b82523-JB9oevKyXWfc.png', 'No Game No Life'
    UNION ALL SELECT 'Shiro', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b82525-sKk2FGRKN4aK.png', 'No Game No Life'
    UNION ALL SELECT 'Stephanie Dola', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b82527-uwdWwl1qhzqC.png', 'No Game No Life'
    UNION ALL SELECT 'Meliodas', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b72921-XDHNd1wflN6P.png', 'The Seven Deadly Sins'
    UNION ALL SELECT 'Elizabeth Liones', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b72923-Hidpb955mwMW.png', 'The Seven Deadly Sins'
    UNION ALL SELECT 'Ban', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b77605-NrjhQwZwgJ3l.png', 'The Seven Deadly Sins'
    UNION ALL SELECT 'Soma Yukihira', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b75216-KDU8333eIcqf.jpg', 'Food Wars!: Shokugeki no Soma'
    UNION ALL SELECT 'Erina Nakiri', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b75284-4Hiyq7DOwvy7.png', 'Food Wars!: Shokugeki no Soma'
    UNION ALL SELECT 'Megumi Tadokoro', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b76026-cQAQTlZFfG2e.png', 'Food Wars!: Shokugeki no Soma'
    UNION ALL SELECT 'Yuu Otosaka', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b88950-0ER2ke5pswxq.png', 'Charlotte'
    UNION ALL SELECT 'Nao Tomori', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/88951-bRm610RrrXp9.jpg', 'Charlotte'
    UNION ALL SELECT 'Joujirou Takajou', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b88952-0wmPqlWytiRx.png', 'Charlotte'
    UNION ALL SELECT 'Shoya Ishida', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b80491-NK6pxb6oH61P.png', 'A Silent Voice'
    UNION ALL SELECT 'Shoko Nishimiya', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b80243-RzxE51iUU5eq.png', 'A Silent Voice'
    UNION ALL SELECT 'Naoka Ueno', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/124026-KcQmX7heg7im.jpg', 'A Silent Voice'
    UNION ALL SELECT 'Cid Kageno', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b136837-3WR22FYet8Hv.jpg', 'The Eminence in Shadow'
    UNION ALL SELECT 'Alpha', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b162246-IbbxkhNJFDN5.png', 'The Eminence in Shadow'
    UNION ALL SELECT 'Beta', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b162247-R6OrAuT1FwL4.png', 'The Eminence in Shadow'
    UNION ALL SELECT 'Subaru Natsuki', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b88573-F8yMTK9GhnTA.png', 'Re:ZERO -Starting Life in Another World-'
    UNION ALL SELECT 'Emilia', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b88572-IzTwXEHSobRs.jpg', 'Re:ZERO -Starting Life in Another World-'
    UNION ALL SELECT 'Rem', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b88575-Ayu8UPDA8NS6.png', 'Re:ZERO -Starting Life in Another World-'
    UNION ALL SELECT 'Ram', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b88576-NWkotUiJ3mK3.png', 'Re:ZERO -Starting Life in Another World-'
    UNION ALL SELECT 'Ainz Ooal Gown', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b89103-ZsnA0r77GHsR.png', 'Overlord'
    UNION ALL SELECT 'Albedo', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b89122-Gj7MBs7F5cMJ.png', 'Overlord'
    UNION ALL SELECT 'Shalltear Bloodfallen', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b89121-N8hzLH4nfWna.png', 'Overlord'
    UNION ALL SELECT 'Shinei Nouzen', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b141060-ZJFvHqBBSvhN.png', '86 -Eighty Six-'
    UNION ALL SELECT 'Vladilena Milize', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b141061-jqIhB9jmClQ3.png', '86 -Eighty Six-'
    UNION ALL SELECT 'Raiden Shuga', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b174872-HrQxhw9BbfyI.jpg', '86 -Eighty Six-'
    UNION ALL SELECT 'Ken Kaneki', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b87275-mb13EWZBdbh3.png', 'Tokyo Ghoul'
    UNION ALL SELECT 'Touka Kirishima', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b87277-oUaqrI1iBzu6.png', 'Tokyo Ghoul'
    UNION ALL SELECT 'Rize Kamishiro', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b88413-FmAvV0hGSljG.png', 'Tokyo Ghoul'
    UNION ALL SELECT 'Amane Fujimiya', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b195601-rDhWj5yC1BAe.png', 'The Angel Next Door Spoils Me Rotten'
    UNION ALL SELECT 'Mahiru Shiina', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b195602-Cc0vrUDl7r15.png', 'The Angel Next Door Spoils Me Rotten'
    UNION ALL SELECT 'Masamune Makabe', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b81967-vfprXRXeNdgq.png', 'Masamune-kun''s Revenge'
    UNION ALL SELECT 'Aki Adagaki', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b76364-ATlG8j4fx3vg.png', 'Masamune-kun''s Revenge'
    UNION ALL SELECT 'Lugh Tuatha De', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b157687-F64XEDMqU9hX.png', 'The World''s Finest Assassin Gets Reincarnated in Another World as an Aristocrat'
    UNION ALL SELECT 'Tarte', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b157689-JynXVx2niy2I.png', 'The World''s Finest Assassin Gets Reincarnated in Another World as an Aristocrat'
    UNION ALL SELECT 'Aqua Hoshino', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b183885-HOmw8CqcJdv3.jpg', 'Oshi no Ko'
    UNION ALL SELECT 'Ruby Hoshino', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b183884-iyo3BmTuhJ0l.jpg', 'Oshi no Ko'
    UNION ALL SELECT 'Ai Hoshino', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b172759-cccVhJ2fQA92.png', 'Oshi no Ko'
    UNION ALL SELECT 'Anos Voldigoad', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b138595-Z6j0gP9s7avX.png', 'The Misfit of Demon King Academy'
    UNION ALL SELECT 'Misha Necron', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b138596-vH3vzyBOd1gO.png', 'The Misfit of Demon King Academy'
    UNION ALL SELECT 'Sasha Necron', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b139562-DAiieWEILhKa.png', 'The Misfit of Demon King Academy'
    UNION ALL SELECT 'Tetsuya Kuroko', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b18769-1SOeKdgkjBef.png', 'Kuroko''s Basketball'
    UNION ALL SELECT 'Taiga Kagami', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b18770-iLAk9O3GGUvN.png', 'Kuroko''s Basketball'
    UNION ALL SELECT 'Seijuro Akashi', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b42038-3xNprwetDcl1.jpg', 'Kuroko''s Basketball'
    UNION ALL SELECT 'Raku Ichijo', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b48393-XwciXYkyzTMY.png', 'Nisekoi: False Love'
    UNION ALL SELECT 'Chitoge Kirisaki', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b48391-SuJot8cVKjHj.png', 'Nisekoi: False Love'
    UNION ALL SELECT 'Kosaki Onodera', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b52723-YbLFn4JmoAVQ.png', 'Nisekoi: False Love'
    UNION ALL SELECT 'Yuu Izumi', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b155701-fBaTQgKGLe4O.jpg', 'Shikimori''s Not Just a Cutie'
    UNION ALL SELECT 'Micchon Shikimori', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b155702-S8irhsg4QTPf.png', 'Shikimori''s Not Just a Cutie'
    UNION ALL SELECT 'Wakana Gojo', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b133678-IitCgjDxQGgu.png', 'My Dress-Up Darling'
    UNION ALL SELECT 'Marin Kitagawa', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b133676-kV2czE3C8Qls.png', 'My Dress-Up Darling'
    UNION ALL SELECT 'Rudeus Greyrat', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b88348-bIe5XnXdRpmX.png', 'Mushoku Tensei: Jobless Reincarnation'
    UNION ALL SELECT 'Roxy Migurdia', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b88350-QU1iwgZ887U8.png', 'Mushoku Tensei: Jobless Reincarnation'
    UNION ALL SELECT 'Eris Boreas Greyrat', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b88349-5dsNUah3oBj8.png', 'Mushoku Tensei: Jobless Reincarnation'
    UNION ALL SELECT 'Sakuta Azusagawa', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/n127221-Wxg4xFtW4kaJ.png', 'Rascal Does Not Dream of Bunny Girl Senpai'
    UNION ALL SELECT 'Mai Sakurajima', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b127222-Jh5hhP7vZ7s1.png', 'Rascal Does Not Dream of Bunny Girl Senpai'
    UNION ALL SELECT 'Tomoe Koga', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b127840-z2LUox2R2Ivg.jpg', 'Rascal Does Not Dream of Bunny Girl Senpai'
    UNION ALL SELECT 'Sorata Kanda', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b64169-0VDQyhn3Mbod.png', 'The Pet Girl of Sakurasou'
    UNION ALL SELECT 'Mashiro Shiina', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b61371-rhWX0wz2DDs3.jpg', 'The Pet Girl of Sakurasou'
    UNION ALL SELECT 'Nanami Aoyama', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b64167-qMxw0Sijwc18.png', 'The Pet Girl of Sakurasou'
    UNION ALL SELECT 'Narumi Momose', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b122190-3VC3pxCguyu7.png', 'Wotakoi: Love Is Hard for Otaku'
    UNION ALL SELECT 'Hirotaka Nifuji', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b122189-ai5CYyRv1CAH.png', 'Wotakoi: Love Is Hard for Otaku'
    UNION ALL SELECT 'Elaina', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b125736-LIaof9PjXvH3.png', 'Wandering Witch: The Journey of Elaina'
    UNION ALL SELECT 'Saya', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b149041-LtLzGLz06SR6.png', 'Wandering Witch: The Journey of Elaina'
    UNION ALL SELECT 'Maple', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b147892-sL0t1VEMhC6p.png', 'BOFURI: I Don''t Want to Get Hurt, so I''ll Max Out My Defense'
    UNION ALL SELECT 'Sally', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b147893-t481NA7vtmdF.png', 'BOFURI: I Don''t Want to Get Hurt, so I''ll Max Out My Defense'
    UNION ALL SELECT 'Goblin Slayer', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b126458-wCulCEFEPZSK.png', 'Goblin Slayer'
    UNION ALL SELECT 'Priestess', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b126483-NQuBqaXHUJO2.jpg', 'Goblin Slayer'
    UNION ALL SELECT 'High Elf Archer', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b126457-leHoOLIOZy2a.png', 'Goblin Slayer'
    UNION ALL SELECT 'Kyosuke Kosaka', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/n24543-qLUZzy8FKvJY.png', 'My Little Sister Can''t Be This Cute'
    UNION ALL SELECT 'Kirino Kosaka', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b24544-Z6aOiDqsBE6t.png', 'My Little Sister Can''t Be This Cute'
    UNION ALL SELECT 'Tatsuya Shiba', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b55743-g5JD7Dj6iP7R.png', 'The Irregular at Magic High School'
    UNION ALL SELECT 'Miyuki Shiba', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b55741-FX0mwEYDYZmw.png', 'The Irregular at Magic High School'
    UNION ALL SELECT 'Yoshida', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b127924-UcmUep3PZq6G.jpg', 'Higehiro'
    UNION ALL SELECT 'Sayu Ogiwara', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b127925-i0JAx5K81uDQ.png', 'Higehiro'
    UNION ALL SELECT 'Sung Jinwoo', 'Protagonist', NULL, 'Solo Leveling'
    UNION ALL SELECT 'Cha Hae-In', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b138789-AhE8m0LWjE7E.png', 'Solo Leveling'
    UNION ALL SELECT 'Kotaro Azumi', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b121812-etw072u4Xzp4.png', 'Tsuki ga Kirei'
    UNION ALL SELECT 'Akane Mizuno', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b121810-RQGbA7CwgItR.png', 'Tsuki ga Kirei'
    UNION ALL SELECT 'Yui Hirasawa', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b19565-7gMiEAm7NGNK.png', 'K-On!'
    UNION ALL SELECT 'Mio Akiyama', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b19566-XKsMgf370b4m.png', 'K-On!'
    UNION ALL SELECT 'Ritsu Tainaka', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b19567-ztMNJBxTNqmZ.png', 'K-On!'
    UNION ALL SELECT 'Mugi Kotobuki', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b19568-pF5UBfB6U8G2.png', 'K-On!'
    UNION ALL SELECT 'Kafka Hibino', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b180692-rPGXuxhcKw5N.png', 'Kaiju No. 8'
    UNION ALL SELECT 'Mina Ashiro', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b180693-i9RZuHTDwXov.png', 'Kaiju No. 8'
    UNION ALL SELECT 'Reno Ichikawa', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b180694-Q0Ocr4aqBu4k.png', 'Kaiju No. 8'
    UNION ALL SELECT 'Chisato Nishikigi', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b260329-1Z5n1QgViEBI.png', 'Lycoris Recoil'
    UNION ALL SELECT 'Takina Inoue', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b260328-GVvi4r6RKivm.png', 'Lycoris Recoil'
    UNION ALL SELECT 'Mahiro Oyama', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b130822-P3fYMPhllQLL.png', 'Onimai: I''m Now Your Sister!'
    UNION ALL SELECT 'Mihari Oyama', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b130823-zK793dPoJnRv.png', 'Onimai: I''m Now Your Sister!'
    UNION ALL SELECT 'Hajime Nagumo', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b132848-HsUfgM0nr2Dz.jpg', 'Arifureta: From Commonplace to World''s Strongest'
    UNION ALL SELECT 'Yue', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b132847-rxYUEsbcLxTm.png', 'Arifureta: From Commonplace to World''s Strongest'
    UNION ALL SELECT 'Hitori Gotoh', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b257562-Ru35NYPfsqhY.png', 'Bocchi the Rock!'
    UNION ALL SELECT 'Nijika Ijichi', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b261674-a8tJYvtzqWgC.png', 'Bocchi the Rock!'
    UNION ALL SELECT 'Ryo Yamada', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b264529-BvEusZnJLD2Y.png', 'Bocchi the Rock!'
    UNION ALL SELECT 'Ikuyo Kita', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b266041-1HKgjJGP2MmM.png', 'Bocchi the Rock!'
    UNION ALL SELECT 'Haruka Sakura', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b230204-cNRNjAj1FP4j.png', 'Wind Breaker'
    UNION ALL SELECT 'Hayato Suo', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b255629-dnDEPOiRH5Wo.jpg', 'Wind Breaker'
    UNION ALL SELECT 'Akihiko Nirei', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b255627-UG5olFBkfpTO.jpg', 'Wind Breaker'
    UNION ALL SELECT 'Hotaru Hinase', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b221145-RIc286k5ZPUo.jpg', 'A Condition Called Love'
    UNION ALL SELECT 'Hananoi', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b172523-pV7Ji4HsVEnd.png', 'A Condition Called Love'
    UNION ALL SELECT 'Yumeko Jabami', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b121889-ABsurpy5SjOW.png', 'Kakegurui'
    UNION ALL SELECT 'Mary Saotome', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b122687-jl1wk9rjO57e.png', 'Kakegurui'
    UNION ALL SELECT 'Ryota Suzui', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b122688-DdMMQtWRdchY.png', 'Kakegurui'
    UNION ALL SELECT 'Momo Ayase', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b222594-24Jn7qlI5spH.png', 'Dan Da Dan'
    UNION ALL SELECT 'Okarun', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b222593-qBqUvpodooAI.png', 'Dan Da Dan'
    UNION ALL SELECT 'Aira Shiratori', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b245466-rd5I5mchZ3bv.png', 'Dan Da Dan'
    UNION ALL SELECT 'Frieren', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b176754-PCnpqIOkjhFk.png', 'Frieren: Beyond Journey''s End'
    UNION ALL SELECT 'Fern', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b183965-uGFohBjlFoTp.png', 'Frieren: Beyond Journey''s End'
    UNION ALL SELECT 'Stark', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b184313-CQl6GSt4RSny.jpg', 'Frieren: Beyond Journey''s End'
    UNION ALL SELECT 'Decim', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b81853-CY99xwoziDG4.png', 'Death Parade'
    UNION ALL SELECT 'Chiyuki', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b158220-HEGJeedD9tBX.jpg', 'Death Parade'
    UNION ALL SELECT 'Wein Salema Arbalest', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b206359-djoSGPyvgZW4.png', 'The Genius Prince''s Guide to Raising a Nation Out of Debt'
    UNION ALL SELECT 'Ninym Ralei', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b206374-2idUUtEdB1Lo.jpg', 'The Genius Prince''s Guide to Raising a Nation Out of Debt'
    UNION ALL SELECT 'Hiro', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b124380-ct1wJHIl9BY1.jpg', 'Darling in the FranXX'
    UNION ALL SELECT 'Zero Two', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b124381-2gAVq76HPfL2.png', 'Darling in the FranXX'
    UNION ALL SELECT 'Ichigo', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b124382-bSBkjtYjJQtr.png', 'Darling in the FranXX'
    UNION ALL SELECT 'Bell Cranel', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b88860-catfcwlvUYst.jpg', 'Is It Wrong to Try to Pick Up Girls in a Dungeon?'
    UNION ALL SELECT 'Hestia', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b87654-UmmuLPwSK2Hd.jpg', 'Is It Wrong to Try to Pick Up Girls in a Dungeon?'
    UNION ALL SELECT 'Aiz Wallenstein', 'Main', NULL, 'Is It Wrong to Try to Pick Up Girls in a Dungeon?'
    UNION ALL SELECT 'Rin Okumura', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b24482-E6087V4uAVqL.jpg', 'Blue Exorcist'
    UNION ALL SELECT 'Yukio Okumura', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b24734-GgVZoNAPnxoc.png', 'Blue Exorcist'
    UNION ALL SELECT 'Shiemi Moriyama', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b30430-LwO3yM6dg0HF.png', 'Blue Exorcist'
    UNION ALL SELECT 'Naofumi Iwatani', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b88817-Aku5CuN6wO2z.png', 'The Rising of the Shield Hero'
    UNION ALL SELECT 'Raphtalia', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b88889-CWYytVbCOPsV.png', 'The Rising of the Shield Hero'
    UNION ALL SELECT 'Filo', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b126828-nZDnMK4Bw7f9.png', 'The Rising of the Shield Hero'
    UNION ALL SELECT 'Nina Iseri', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b306614-2oZw0E9uGQmj.jpg', 'Girls Band Cry'
    UNION ALL SELECT 'Momoka Kawaragi', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b306616-nw5AIrGklnrX.jpg', 'Girls Band Cry'
    UNION ALL SELECT 'Subaru Awa', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b306618-f1t2mQNAQgdl.jpg', 'Girls Band Cry'
    UNION ALL SELECT 'Jinta Yadomi', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b40591-PFcHVI98QgnI.jpg', 'Anohana: The Flower We Saw That Day'
    UNION ALL SELECT 'Menma', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b40592-mAEyaQyJu5oc.png', 'Anohana: The Flower We Saw That Day'
    UNION ALL SELECT 'Naruko Anjo', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b40593-3N05kRft0s8d.jpg', 'Anohana: The Flower We Saw That Day'
    UNION ALL SELECT 'Junta Shiraishi', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b173331-DJo02GVou1Cj.png', 'Kubo Won''t Let Me Be Invisible'
    UNION ALL SELECT 'Nagisa Kubo', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b164986-FewavqJshmYl.png', 'Kubo Won''t Let Me Be Invisible'
    UNION ALL SELECT 'Kyotaro Ichikawa', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b174191-ZxpNhPXKgxhX.jpg', 'The Dangers in My Heart'
    UNION ALL SELECT 'Anna Yamada', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b174190-Yl9xcIc5VTtI.jpg', 'The Dangers in My Heart'
    UNION ALL SELECT 'Kimihiko Kimizuka', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b161741-vkQIscqFltd9.png', 'The Detective Is Already Dead'
    UNION ALL SELECT 'Siesta', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b161742-5YJ759FUsZNf.png', 'The Detective Is Already Dead'
    UNION ALL SELECT 'Tsuyoshi Mukouda', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b157881-uLcY9D0sFskw.png', 'Campfire Cooking in Another World with My Absurd Skill'
    UNION ALL SELECT 'Fell', 'Main', NULL, 'Campfire Cooking in Another World with My Absurd Skill'
    UNION ALL SELECT 'Fran', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b127603-CixEdBk9ItUU.png', 'Reincarnated as a Sword'
    UNION ALL SELECT 'Teacher', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b137864-p4UOJKVpNM4Z.png', 'Reincarnated as a Sword'
    UNION ALL SELECT 'Toka Mimori', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b246652-Lw1l03jY21nT.png', 'Failure Frame'
    UNION ALL SELECT 'Seras Ashrain', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b246647-B39KOSBscGHW.png', 'Failure Frame'
    UNION ALL SELECT 'Piggymaru', 'Supporting', 'https://shikimori.one/system/characters/original/247283.jpg?1713831956', 'Failure Frame'
    UNION ALL SELECT 'Vicious', 'Supporting', NULL, 'Failure Frame'
    UNION ALL SELECT 'Pastry Mille Morteln', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b294307-cA9gcSOb3S8a.jpg', 'Sweet Reincarnation'
    UNION ALL SELECT 'Licorice Mille Hubarek', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b294314-xFcCOcU83pyy.jpg', 'Sweet Reincarnation'
    UNION ALL SELECT 'Marcarullo Doroba', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b294308-ytJ1ZnMTSIPy.png', 'Sweet Reincarnation'
    UNION ALL SELECT 'Luminito Aidilichpa', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b294313-EKwOroij73Hd.png', 'Sweet Reincarnation'
    UNION ALL SELECT 'Eiji Kitahama', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b140040-THXGShpmDQwl.jpg', 'Pseudo Harem'
    UNION ALL SELECT 'Rin Nanakura', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b140039-cAGR64s5lOBe.png', 'Pseudo Harem'
    UNION ALL SELECT 'Ayaka Nanakura', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b330263-ly8vtku30404.png', 'Pseudo Harem'
    UNION ALL SELECT 'Motokuni Nakayama', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b339578-MbFNNS9MHOam.png', 'Pseudo Harem'
    UNION ALL SELECT 'Natsuki Ikaruga', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b310065-FdJ6tsHrdomE.png', 'ATRI: My Dear Moments'
    UNION ALL SELECT 'Atri', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b198283-zPt3Ec85k4d3.png', 'ATRI: My Dear Moments'
    UNION ALL SELECT 'Minamo Kamishiro', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b313993-6SXGKCnmDnaT.jpg', 'ATRI: My Dear Moments'
    UNION ALL SELECT 'Ryuuji Nojima', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b313995-KW3yNlh7i0yc.jpg', 'ATRI: My Dear Moments'
    UNION ALL SELECT 'Shiki Ichinose', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b174901-vsAAYYr9HU1T.png', 'Tougen Anki'
    UNION ALL SELECT 'Naito Mudano', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b181339-wh2LH48Bw3tN.png', 'Tougen Anki'
    UNION ALL SELECT 'Jin Kougasaki', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b181340-ZWQTlkhmJsp3.png', 'Tougen Anki'
    UNION ALL SELECT 'Homare Byobugaura', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b181338-hfdXv2t3C5zv.jpg', 'Tougen Anki'
    UNION ALL SELECT 'Will Serfort', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b212394-LBHoN071nIuu.png', 'Wistoria: Wand and Sword'
    UNION ALL SELECT 'Elfaria Alvis Serfort', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b326398-wuRiW6ZhqdAL.png', 'Wistoria: Wand and Sword'
    UNION ALL SELECT 'Colette Loire', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b212586-prPLiQ7DOCNU.png', 'Wistoria: Wand and Sword'
    UNION ALL SELECT 'Zion Alster', 'Supporting', 'https://shikimori.one/system/characters/original/243801.jpg?1708910082', 'Wistoria: Wand and Sword'
    UNION ALL SELECT 'Ittoki Sakuraba', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b276197-v0q1uAG4Wh1v.png', 'Shinobi no Ittoki'
    UNION ALL SELECT 'Tokisada Kaga', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b276195-DojNaepFiZT4.png', 'Shinobi no Ittoki'
    UNION ALL SELECT 'Kosetsu', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b276196-fFbKW2b0WH6A.png', 'Shinobi no Ittoki'
    UNION ALL SELECT 'Yuka Sakuraba', 'Supporting', NULL, 'Shinobi no Ittoki'
) AS t
JOIN Anime a ON a.title = t.anime_title COLLATE utf8mb4_0900_ai_ci;

INSERT INTO Voice (voice_actor_id, character_id, role_priority)
SELECT va.voice_actor_id, c.character_id, t.role_priority
FROM (
    SELECT 'Mayumi Tanaka' AS actor_name, 'Monkey D. Luffy' AS character_name, 'One Piece' AS anime_title, 'Main' AS role_priority
    UNION ALL SELECT 'Kazuya Nakai', 'Roronoa Zoro', 'One Piece', 'Main'
    UNION ALL SELECT 'Akemi Okamura', 'Nami', 'One Piece', 'Main'
    UNION ALL SELECT 'Hiroaki Hirata', 'Sanji', 'One Piece', 'Main'
    UNION ALL SELECT 'Miho Okasaki', 'Rimuru Tempest', 'That Time I Got Reincarnated as a Slime', 'Main'
    UNION ALL SELECT 'Makoto Furukawa', 'Benimaru', 'That Time I Got Reincarnated as a Slime', 'Main'
    UNION ALL SELECT 'Natsuki Hanae', 'Kousei Arima', 'Your Lie in April', 'Main'
    UNION ALL SELECT 'Risa Taneda', 'Kaori Miyazono', 'Your Lie in April', 'Main'
    UNION ALL SELECT 'Ayane Sakura', 'Tsubaki Sawabe', 'Your Lie in April', 'Supporting'
    UNION ALL SELECT 'Shouya Chiba', 'Kiyotaka Ayanokouji', 'Classroom of the Elite', 'Main'
    UNION ALL SELECT 'Ai Kayano', 'Suzune Horikita', 'Classroom of the Elite', 'Main'
    UNION ALL SELECT 'Minami Tsuda', 'Kikyou Kushida', 'Classroom of the Elite', 'Main'
    UNION ALL SELECT 'Masakazu Morita', 'Ichigo Kurosaki', 'Bleach', 'Main'
    UNION ALL SELECT 'Fumiko Orikasa', 'Rukia Kuchiki', 'Bleach', 'Main'
    UNION ALL SELECT 'Yuki Matsuoka', 'Orihime Inoue', 'Bleach', 'Main'
    UNION ALL SELECT 'Noriaki Sugiyama', 'Uryu Ishida', 'Bleach', 'Supporting'
    UNION ALL SELECT 'Gakuto Kajiwara', 'Asta', 'Black Clover', 'Main'
    UNION ALL SELECT 'Nobunaga Shimazaki', 'Yuno', 'Black Clover', 'Main'
    UNION ALL SELECT 'Daiki Yamashita', 'Izuku Midoriya', 'My Hero Academia', 'Main'
    UNION ALL SELECT 'Nobuhiko Okamoto', 'Katsuki Bakugo', 'My Hero Academia', 'Main'
    UNION ALL SELECT 'Ayane Sakura', 'Ochaco Uraraka', 'My Hero Academia', 'Main'
    UNION ALL SELECT 'Yuki Kaji', 'Shoto Todoroki', 'My Hero Academia', 'Main'
    UNION ALL SELECT 'Jun Fukuyama', 'Koro-sensei', 'Assassination Classroom', 'Main'
    UNION ALL SELECT 'Rie Kugimiya', 'Nagisa Shiota', 'Assassination Classroom', 'Main'
    UNION ALL SELECT 'Kaito Ishikawa', 'Karma Akabane', 'Assassination Classroom', 'Main'
    UNION ALL SELECT 'Kensho Ono', 'Shinra Kusakabe', 'Fire Force', 'Main'
    UNION ALL SELECT 'Hiroshi Kamiya', 'Yuzuru Otonashi', 'Angel Beats!', 'Main'
    UNION ALL SELECT 'Kana Hanazawa', 'Kanade Tachibana', 'Angel Beats!', 'Main'
    UNION ALL SELECT 'Junko Takeuchi', 'Naruto Uzumaki', 'Naruto', 'Main'
    UNION ALL SELECT 'Noriaki Sugiyama', 'Sasuke Uchiha', 'Naruto', 'Main'
    UNION ALL SELECT 'Chie Nakamura', 'Sakura Haruno', 'Naruto', 'Main'
    UNION ALL SELECT 'Kazuhiko Inoue', 'Kakashi Hatake', 'Naruto', 'Supporting'
    UNION ALL SELECT 'Masako Nozawa', 'Son Goku', 'Dragon Ball', 'Main'
    UNION ALL SELECT 'Hiromi Tsuru', 'Bulma', 'Dragon Ball', 'Main'
    UNION ALL SELECT 'Kohei Miyauchi', 'Master Roshi', 'Dragon Ball', 'Supporting'
    UNION ALL SELECT 'Kaito Ishikawa', 'Yoichi Isagi', 'Blue Lock', 'Main'
    UNION ALL SELECT 'Kazuyuki Okitsu', 'Meguru Bachira', 'Blue Lock', 'Main'
    UNION ALL SELECT 'Chris Lee', 'Yuta Togashi', 'Love, Chunibyo & Other Delusions', 'Main'
    UNION ALL SELECT 'Maaya Uchida', 'Rikka Takanashi', 'Love, Chunibyo & Other Delusions', 'Main'
    UNION ALL SELECT 'Sumire Uesaka', 'Sanae Dekomori', 'Love, Chunibyo & Other Delusions', 'Main'
    UNION ALL SELECT 'Makoto Furukawa', 'Saitama', 'One Punch Man', 'Main'
    UNION ALL SELECT 'Kaito Ishikawa', 'Genos', 'One Punch Man', 'Main'
    UNION ALL SELECT 'Aoi Yuuki', 'Tatsumaki', 'One Punch Man', 'Supporting'
    UNION ALL SELECT 'Miyu Tomita', 'Riko', 'Made in Abyss', 'Main'
    UNION ALL SELECT 'Mariya Ise', 'Nanachi', 'Made in Abyss', 'Main'
    UNION ALL SELECT 'Kikunosuke Toya', 'Denji', 'Chainsaw Man', 'Main'
    UNION ALL SELECT 'Ai Fairouz', 'Power', 'Chainsaw Man', 'Main'
    UNION ALL SELECT 'Tomori Kusunoki', 'Makima', 'Chainsaw Man', 'Main'
    UNION ALL SELECT 'Shogo Sakata', 'Aki Hayakawa', 'Chainsaw Man', 'Supporting'
    UNION ALL SELECT 'Yuki Shin', 'Takemichi Hanagaki', 'Tokyo Revengers', 'Main'
    UNION ALL SELECT 'Yoshitsugu Matsuoka', 'Futaro Uesugi', 'The Quintessential Quintuplets', 'Main'
    UNION ALL SELECT 'Kana Hanazawa', 'Ichika Nakano', 'The Quintessential Quintuplets', 'Main'
    UNION ALL SELECT 'Ayane Sakura', 'Nino Nakano', 'The Quintessential Quintuplets', 'Main'
    UNION ALL SELECT 'Yuki Kaji', 'Satoru Fujinuma', 'Erased', 'Main'
    UNION ALL SELECT 'Takuya Eguchi', 'Loid Forger', 'Spy x Family', 'Main'
    UNION ALL SELECT 'Atsumi Tanezaki', 'Anya Forger', 'Spy x Family', 'Main'
    UNION ALL SELECT 'Saori Hayami', 'Yor Forger', 'Spy x Family', 'Main'
    UNION ALL SELECT 'Manaka Iwami', 'Tohru Honda', 'Fruits Basket', 'Main'
    UNION ALL SELECT 'Yuma Uchida', 'Kyo Sohma', 'Fruits Basket', 'Main'
    UNION ALL SELECT 'Yuichi Nakamura', 'Yuki Sohma', 'Fruits Basket', 'Main'
    UNION ALL SELECT 'Setsuo Ito', 'Shigeo Kageyama', 'Mob Psycho 100', 'Main'
    UNION ALL SELECT 'Takahiro Sakurai', 'Arataka Reigen', 'Mob Psycho 100', 'Main'
    UNION ALL SELECT 'Takuya Eguchi', 'Hachiman Hikigaya', 'My Teen Romantic Comedy SNAFU', 'Main'
    UNION ALL SELECT 'Saori Hayami', 'Yukino Yukinoshita', 'My Teen Romantic Comedy SNAFU', 'Main'
    UNION ALL SELECT 'Nao Toyama', 'Yui Yuigahama', 'My Teen Romantic Comedy SNAFU', 'Main'
    UNION ALL SELECT 'Haruka Tomatsu', 'Kyoko Hori', 'Horimiya', 'Main'
    UNION ALL SELECT 'Koki Uchiyama', 'Izumi Miyamura', 'Horimiya', 'Main'
    UNION ALL SELECT 'Shuichi Ikeda', 'Akira Tendo', 'Zom 100: Bucket List of the Dead', 'Main'
    UNION ALL SELECT 'Chiaki Kobayashi', 'Mash Burnedead', 'Mashle: Magic and Muscles', 'Main'
    UNION ALL SELECT 'Jun Fukushima', 'Kazuma Satou', 'KonoSuba: God''s Blessing on This Wonderful World!', 'Main'
    UNION ALL SELECT 'Sora Amamiya', 'Aqua', 'KonoSuba: God''s Blessing on This Wonderful World!', 'Main'
    UNION ALL SELECT 'Rie Takahashi', 'Megumin', 'KonoSuba: God''s Blessing on This Wonderful World!', 'Main'
    UNION ALL SELECT 'Ai Kayano', 'Darkness', 'KonoSuba: God''s Blessing on This Wonderful World!', 'Main'
    UNION ALL SELECT 'Yuki Takada', 'Nishikata', 'Teasing Master Takagi-san', 'Main'
    UNION ALL SELECT 'Rie Takahashi', 'Takagi', 'Teasing Master Takagi-san', 'Main'
    UNION ALL SELECT 'Yusuke Kobayashi', 'Senku Ishigami', 'Dr. Stone', 'Main'
    UNION ALL SELECT 'Makoto Furukawa', 'Taiju Oki', 'Dr. Stone', 'Main'
    UNION ALL SELECT 'Nobunaga Shimazaki', 'Tsukasa Shishio', 'Dr. Stone', 'Main'
    UNION ALL SELECT 'Ryunosuke Kamiki', 'Taki Tachibana', 'Your Name.', 'Main'
    UNION ALL SELECT 'Mone Kamishiraishi', 'Mitsuha Miyamizu', 'Your Name.', 'Main'
    UNION ALL SELECT 'Masami Nagasawa', 'Mayu Okudera', 'Your Name.', 'Supporting'
    UNION ALL SELECT 'Kotaro Daigo', 'Hodaka Morishima', 'Weathering with You', 'Main'
    UNION ALL SELECT 'Nana Mori', 'Hina Amano', 'Weathering with You', 'Main'
    UNION ALL SELECT 'Shun Oguri', 'Keisuke Suga', 'Weathering with You', 'Supporting'
    UNION ALL SELECT 'Tetsuya Kakihara', 'Natsu Dragneel', 'Fairy Tail', 'Main'
    UNION ALL SELECT 'Aya Hirano', 'Lucy Heartfilia', 'Fairy Tail', 'Main'
    UNION ALL SELECT 'Sayaka Ohara', 'Erza Scarlet', 'Fairy Tail', 'Main'
    UNION ALL SELECT 'Yuichi Nakamura', 'Gray Fullbuster', 'Fairy Tail', 'Supporting'
    UNION ALL SELECT 'Yoshitsugu Matsuoka', 'Shido Itsuka', 'Date A Live', 'Main'
    UNION ALL SELECT 'Marina Inoue', 'Tohka Yatogami', 'Date A Live', 'Main'
    UNION ALL SELECT 'Sora Amamiya', 'Kurumi Tokisaki', 'Date A Live', 'Main'
    UNION ALL SELECT 'Aoi Koga', 'Kaguya Shinomiya', 'Kaguya-sama: Love Is War', 'Main'
    UNION ALL SELECT 'Makoto Furukawa', 'Miyuki Shirogane', 'Kaguya-sama: Love Is War', 'Main'
    UNION ALL SELECT 'Konomi Kohara', 'Chika Fujiwara', 'Kaguya-sama: Love Is War', 'Supporting'
    UNION ALL SELECT 'Yoshitsugu Matsuoka', 'Kirito', 'Sword Art Online', 'Main'
    UNION ALL SELECT 'Haruka Tomatsu', 'Asuna Yuuki', 'Sword Art Online', 'Main'
    UNION ALL SELECT 'Hiroaki Hirata', 'Klein', 'Sword Art Online', 'Supporting'
    UNION ALL SELECT 'Ayumu Murase', 'Shoyo Hinata', 'Haikyu!!', 'Main'
    UNION ALL SELECT 'Kaito Ishikawa', 'Tobio Kageyama', 'Haikyu!!', 'Main'
    UNION ALL SELECT 'Jun Fukuyama', 'Lelouch Lamperouge', 'Code Geass: Lelouch of the Rebellion', 'Main'
    UNION ALL SELECT 'Takahiro Sakurai', 'Suzaku Kururugi', 'Code Geass: Lelouch of the Rebellion', 'Main'
    UNION ALL SELECT 'Yukana', 'C.C.', 'Code Geass: Lelouch of the Rebellion', 'Main'
    UNION ALL SELECT 'Shun Horie', 'Kazuya Kinoshita', 'Rent-a-Girlfriend', 'Main'
    UNION ALL SELECT 'Sora Amamiya', 'Chizuru Mizuhara', 'Rent-a-Girlfriend', 'Main'
    UNION ALL SELECT 'Yoshitsugu Matsuoka', 'Sora', 'No Game No Life', 'Main'
    UNION ALL SELECT 'Ai Kayano', 'Shiro', 'No Game No Life', 'Main'
    UNION ALL SELECT 'Yuki Kaji', 'Meliodas', 'The Seven Deadly Sins', 'Main'
    UNION ALL SELECT 'Sora Amamiya', 'Elizabeth Liones', 'The Seven Deadly Sins', 'Main'
    UNION ALL SELECT 'Tatsuhisa Suzuki', 'Ban', 'The Seven Deadly Sins', 'Main'
    UNION ALL SELECT 'Yoshitsugu Matsuoka', 'Soma Yukihira', 'Food Wars!: Shokugeki no Soma', 'Main'
    UNION ALL SELECT 'Miyu Irino', 'Shoya Ishida', 'A Silent Voice', 'Main'
    UNION ALL SELECT 'Saori Hayami', 'Shoko Nishimiya', 'A Silent Voice', 'Main'
    UNION ALL SELECT 'Aoi Yuuki', 'Naoka Ueno', 'A Silent Voice', 'Supporting'
    UNION ALL SELECT 'Seiichiro Yamashita', 'Cid Kageno', 'The Eminence in Shadow', 'Main'
    UNION ALL SELECT 'Miyu Tomita', 'Alpha', 'The Eminence in Shadow', 'Main'
    UNION ALL SELECT 'Aoi Yuuki', 'Beta', 'The Eminence in Shadow', 'Main'
    UNION ALL SELECT 'Yusuke Kobayashi', 'Subaru Natsuki', 'Re:ZERO -Starting Life in Another World-', 'Main'
    UNION ALL SELECT 'Rie Takahashi', 'Emilia', 'Re:ZERO -Starting Life in Another World-', 'Main'
    UNION ALL SELECT 'Inori Minase', 'Rem', 'Re:ZERO -Starting Life in Another World-', 'Main'
    UNION ALL SELECT 'Yumi Hara', 'Ram', 'Re:ZERO -Starting Life in Another World-', 'Main'
    UNION ALL SELECT 'Satoshi Hino', 'Ainz Ooal Gown', 'Overlord', 'Main'
    UNION ALL SELECT 'Yumi Hara', 'Albedo', 'Overlord', 'Main'
    UNION ALL SELECT 'Hiromi Konno', 'Shalltear Bloodfallen', 'Overlord', 'Main'
    UNION ALL SELECT 'Natsuki Hanae', 'Ken Kaneki', 'Tokyo Ghoul', 'Main'
    UNION ALL SELECT 'Sora Amamiya', 'Touka Kirishima', 'Tokyo Ghoul', 'Main'
    UNION ALL SELECT 'Soma Saito', 'Aqua Hoshino', 'Oshi no Ko', 'Main'
    UNION ALL SELECT 'Rie Takahashi', 'Ai Hoshino', 'Oshi no Ko', 'Supporting'
    UNION ALL SELECT 'Kensuke Sato', 'Tetsuya Kuroko', 'Kuroko''s Basketball', 'Main'
    UNION ALL SELECT 'Yuki Ono', 'Taiga Kagami', 'Kuroko''s Basketball', 'Main'
    UNION ALL SELECT 'Mamoru Miyano', 'Seijuro Akashi', 'Kuroko''s Basketball', 'Supporting'
    UNION ALL SELECT 'Tomokazu Sugita', 'Rudeus Greyrat', 'Mushoku Tensei: Jobless Reincarnation', 'Main'
    UNION ALL SELECT 'Konomi Kohara', 'Roxy Migurdia', 'Mushoku Tensei: Jobless Reincarnation', 'Main'
    UNION ALL SELECT 'Yumi Uchiyama', 'Eris Boreas Greyrat', 'Mushoku Tensei: Jobless Reincarnation', 'Main'
    UNION ALL SELECT 'Kaito Ishikawa', 'Sakuta Azusagawa', 'Rascal Does Not Dream of Bunny Girl Senpai', 'Main'
    UNION ALL SELECT 'Asami Seto', 'Mai Sakurajima', 'Rascal Does Not Dream of Bunny Girl Senpai', 'Main'
    UNION ALL SELECT 'Atsumi Tanezaki', 'Tomoe Koga', 'Rascal Does Not Dream of Bunny Girl Senpai', 'Supporting'
    UNION ALL SELECT 'Tomoyo Kurosawa', 'Narumi Momose', 'Wotakoi: Love Is Hard for Otaku', 'Main'
    UNION ALL SELECT 'Kaori Ishihara', 'Elaina', 'Wandering Witch: The Journey of Elaina', 'Main'
    UNION ALL SELECT 'Yuichi Nakamura', 'Goblin Slayer', 'Goblin Slayer', 'Main'
    UNION ALL SELECT 'Yui Ogura', 'Priestess', 'Goblin Slayer', 'Main'
    UNION ALL SELECT 'Mikako Komatsu', 'High Elf Archer', 'Goblin Slayer', 'Supporting'
    UNION ALL SELECT 'Ryohei Kimura', 'Kyosuke Kosaka', 'My Little Sister Can''t Be This Cute', 'Main'
    UNION ALL SELECT 'Ayana Taketatsu', 'Kirino Kosaka', 'My Little Sister Can''t Be This Cute', 'Main'
    UNION ALL SELECT 'Saori Hayami', 'Miyuki Shiba', 'The Irregular at Magic High School', 'Main'
    UNION ALL SELECT 'Taito Ban', 'Sung Jinwoo', 'Solo Leveling', 'Main'
    UNION ALL SELECT 'Aoi Yuuki', 'Cha Hae-In', 'Solo Leveling', 'Main'
    UNION ALL SELECT 'Aki Toyosaki', 'Yui Hirasawa', 'K-On!', 'Main'
    UNION ALL SELECT 'Yoko Hikasa', 'Mio Akiyama', 'K-On!', 'Main'
    UNION ALL SELECT 'Satomi Sato', 'Ritsu Tainaka', 'K-On!', 'Main'
    UNION ALL SELECT 'Minako Kotobuki', 'Mugi Kotobuki', 'K-On!', 'Main'
    UNION ALL SELECT 'Masaya Fukunishi', 'Kafka Hibino', 'Kaiju No. 8', 'Main'
    UNION ALL SELECT 'Asami Seto', 'Mina Ashiro', 'Kaiju No. 8', 'Main'
    UNION ALL SELECT 'Reina Ueda', 'Chisato Nishikigi', 'Lycoris Recoil', 'Main'
    UNION ALL SELECT 'Shion Wakayama', 'Takina Inoue', 'Lycoris Recoil', 'Main'
    UNION ALL SELECT 'Jun Fukushima', 'Hajime Nagumo', 'Arifureta: From Commonplace to World''s Strongest', 'Main'
    UNION ALL SELECT 'Yoshino Aoyama', 'Hitori Gotoh', 'Bocchi the Rock!', 'Main'
    UNION ALL SELECT 'Sayumi Suzushiro', 'Nijika Ijichi', 'Bocchi the Rock!', 'Main'
    UNION ALL SELECT 'Saku Mizuno', 'Ryo Yamada', 'Bocchi the Rock!', 'Main'
    UNION ALL SELECT 'Ikumi Hayama', 'Ikuyo Kita', 'Bocchi the Rock!', 'Main'
    UNION ALL SELECT 'Saori Hayami', 'Yumeko Jabami', 'Kakegurui', 'Main'
    UNION ALL SELECT 'Shion Wakayama', 'Momo Ayase', 'Dan Da Dan', 'Main'
    UNION ALL SELECT 'Natsuki Hanae', 'Okarun', 'Dan Da Dan', 'Main'
    UNION ALL SELECT 'Atsumi Tanezaki', 'Frieren', 'Frieren: Beyond Journey''s End', 'Main'
    UNION ALL SELECT 'Kana Ichinose', 'Fern', 'Frieren: Beyond Journey''s End', 'Main'
    UNION ALL SELECT 'Chiaki Kobayashi', 'Stark', 'Frieren: Beyond Journey''s End', 'Main'
    UNION ALL SELECT 'Yoshimasa Hosoya', 'Decim', 'Death Parade', 'Main'
    UNION ALL SELECT 'Kenjiro Tsuda', 'Hiro', 'Darling in the FranXX', 'Main'
    UNION ALL SELECT 'Haruka Tomatsu', 'Zero Two', 'Darling in the FranXX', 'Main'
    UNION ALL SELECT 'Ayana Taketatsu', 'Ichigo', 'Darling in the FranXX', 'Main'
    UNION ALL SELECT 'Inori Minase', 'Hestia', 'Is It Wrong to Try to Pick Up Girls in a Dungeon?', 'Main'
    UNION ALL SELECT 'Saori Hayami', 'Aiz Wallenstein', 'Is It Wrong to Try to Pick Up Girls in a Dungeon?', 'Main'
    UNION ALL SELECT 'Nobuhiko Okamoto', 'Rin Okumura', 'Blue Exorcist', 'Main'
    UNION ALL SELECT 'Jun Fukuyama', 'Yukio Okumura', 'Blue Exorcist', 'Main'
    UNION ALL SELECT 'Kaito Ishikawa', 'Naofumi Iwatani', 'The Rising of the Shield Hero', 'Main'
    UNION ALL SELECT 'Asami Seto', 'Raphtalia', 'The Rising of the Shield Hero', 'Main'
    UNION ALL SELECT 'Rina Hidaka', 'Filo', 'The Rising of the Shield Hero', 'Main'
    UNION ALL SELECT 'Miyu Irino', 'Jinta Yadomi', 'Anohana: The Flower We Saw That Day', 'Main'
    UNION ALL SELECT 'Haruka Tomatsu', 'Menma', 'Anohana: The Flower We Saw That Day', 'Main'
    UNION ALL SELECT 'Ai Kayano', 'Naruko Anjo', 'Anohana: The Flower We Saw That Day', 'Main'
    UNION ALL SELECT 'Ryota Suzuki', 'Toka Mimori', 'Failure Frame', 'Main'
    UNION ALL SELECT 'Saki Miyashita', 'Seras Ashrain', 'Failure Frame', 'Main'
    UNION ALL SELECT 'Ayami Tsukui', 'Piggymaru', 'Failure Frame', 'Supporting'
    UNION ALL SELECT 'Ami Koshimizu', 'Vicious', 'Failure Frame', 'Supporting'
    UNION ALL SELECT 'Ayumu Murase', 'Pastry Mille Morteln', 'Sweet Reincarnation', 'Main'
    UNION ALL SELECT 'Kaede Hondo', 'Licorice Mille Hubarek', 'Sweet Reincarnation', 'Main'
    UNION ALL SELECT 'Natsumi Fujiwara', 'Marcarullo Doroba', 'Sweet Reincarnation', 'Supporting'
    UNION ALL SELECT 'Maaya Uchida', 'Luminito Aidilichpa', 'Sweet Reincarnation', 'Supporting'
    UNION ALL SELECT 'Nobuhiko Okamoto', 'Eiji Kitahama', 'Pseudo Harem', 'Main'
    UNION ALL SELECT 'Saori Hayami', 'Rin Nanakura', 'Pseudo Harem', 'Main'
    UNION ALL SELECT 'Mai Narumi', 'Ayaka Nanakura', 'Pseudo Harem', 'Supporting'
    UNION ALL SELECT 'Junichi Suwabe', 'Motokuni Nakayama', 'Pseudo Harem', 'Supporting'
    UNION ALL SELECT 'Kensho Ono', 'Natsuki Ikaruga', 'ATRI: My Dear Moments', 'Main'
    UNION ALL SELECT 'Hikaru Akao', 'Atri', 'ATRI: My Dear Moments', 'Main'
    UNION ALL SELECT 'Minami Takahashi', 'Minamo Kamishiro', 'ATRI: My Dear Moments', 'Supporting'
    UNION ALL SELECT 'Yoshimasa Hosoya', 'Ryuuji Nojima', 'ATRI: My Dear Moments', 'Supporting'
    UNION ALL SELECT 'Kazuki Ura', 'Shiki Ichinose', 'Tougen Anki', 'Main'
    UNION ALL SELECT 'Hiroshi Kamiya', 'Naito Mudano', 'Tougen Anki', 'Main'
    UNION ALL SELECT 'Koutaro Nishiyama', 'Jin Kougasaki', 'Tougen Anki', 'Main'
    UNION ALL SELECT 'Manaka Iwami', 'Homare Byobugaura', 'Tougen Anki', 'Supporting'
    UNION ALL SELECT 'Kohei Amasaki', 'Will Serfort', 'Wistoria: Wand and Sword', 'Main'
    UNION ALL SELECT 'Akira Sekine', 'Elfaria Alvis Serfort', 'Wistoria: Wand and Sword', 'Main'
    UNION ALL SELECT 'Satomi Amano', 'Colette Loire', 'Wistoria: Wand and Sword', 'Main'
    UNION ALL SELECT 'Masaaki Mizunaka', 'Zion Alster', 'Wistoria: Wand and Sword', 'Supporting'
    UNION ALL SELECT 'Ryota Ohsaka', 'Ittoki Sakuraba', 'Shinobi no Ittoki', 'Main'
    UNION ALL SELECT 'Katsuyuki Konishi', 'Tokisada Kaga', 'Shinobi no Ittoki', 'Main'
    UNION ALL SELECT 'Haruka Shiraishi', 'Kosetsu', 'Shinobi no Ittoki', 'Main'
    UNION ALL SELECT 'Kikuko Inoue', 'Yuka Sakuraba', 'Shinobi no Ittoki', 'Supporting'
) AS t
JOIN Voice_Actor va ON va.name = t.actor_name COLLATE utf8mb4_0900_ai_ci
JOIN Anime a        ON a.title = t.anime_title COLLATE utf8mb4_0900_ai_ci
JOIN `Character` c  ON c.name = t.character_name COLLATE utf8mb4_0900_ai_ci AND c.anime_id = a.anime_id;

-- ------------------------------------------------------------
-- 10c. EXTRA CATALOGUE, BATCH 2 (10 more titles from Anime_List.txt)
--      Studio, release year and voice cast were looked up online for each title.
--      * 'The Daily Life of the Immortal King' is a Chinese web anime, so its
--        voice actors are listed as Mandarin.
--      * New studios: founded_year values are approximate (not verified).
--      * poster_url / image_url are NULL; run fetch_posters.js afterwards.
-- ------------------------------------------------------------

INSERT INTO Studio (name, founded_year) VALUES
('Haoliners Animation League', 2013),
('Studio Blanc', 2014),
('Millepensee', 2012),
('GoHands', 2008),
('Maho Film', 2016),
('Studio Mother', 2015),
('Cloud Hearts', 2013),
('ENGI', 2017);

INSERT INTO Anime (title, release_type, release_year, synopsis, poster_url, studio_id, admin_id)
SELECT t.title, t.release_type, t.release_year, t.synopsis, t.poster_url, st.studio_id, @seed_admin
FROM (
    SELECT 'The Daily Life of the Immortal King' AS title, 'ONA' AS release_type, 2020 AS release_year, 'Wang Ling is a cultivation prodigy who levels up every two years, yet all he wants is a quiet high-school life. Tournaments, rivals and wandering monsters keep ruining the plan.' AS synopsis, 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx114121-vxWVgIBlBjox.png' AS poster_url, 'Haoliners Animation League' AS studio_name
    UNION ALL SELECT 'The Reincarnation of the Strongest Exorcist in Another World', 'TV', 2023, 'Betrayed by his allies, the world''s greatest onmyoji is reborn in a magical world. There he finds the local magic weak next to his own arts and the yokai who serve him, and sets out to live an easy life.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx144553-Q5M7iNLHMuCl.jpg', 'Studio Blanc'
    UNION ALL SELECT 'I Got a Cheat Skill in Another World and Became Unrivaled in The Real World, Too', 'TV', 2023, 'Yuya Tenjo, a bullied high schooler, discovers a door to another world where he gains cheat-level powers. Back home, those same abilities start changing his everyday life.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx153845-C47aoKy7wf19.jpg', 'Millepensee'
    UNION ALL SELECT 'The Girl I Like Forgot Her Glasses', 'TV', 2023, 'Komura has a huge crush on his seat partner Mie, who is so near-sighted that she keeps forgetting or breaking her glasses. Every time she squints at him from up close, his heart takes the hit.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx160188-4RvYLaru3vKj.jpg', 'GoHands'
    UNION ALL SELECT 'My Unique Skill Makes Me OP Even at Level 1', 'TV', 2023, 'Ryota Sato is pulled into another world and finds his level is stuck at 1. But his unique skill lets him take any item monsters drop, which makes him far stronger than the numbers suggest.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx148465-JHRudD6EbUVU.jpg', 'Maho Film'
    UNION ALL SELECT 'More Than a Married Couple, But Not Lovers', 'TV', 2022, 'In a school project, mismatched classmates Jiro and Akari must live as a married couple. Each hopes a good score will let them swap to the partner they really like, so they play the perfect spouses.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx141949-tViCIRHPZAyG.jpg', 'Studio Mother'
    UNION ALL SELECT 'Seirei Gensouki: Spirit Chronicles', 'TV', 2021, 'Orphaned Rio grows up in the slums, until he awakens the memories of a young man from Japan and learns he has enormous magical talent. Fate pulls him toward the nobles who shaped his past.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx126546-Jujx9OvKxLzA.jpg', 'TMS Entertainment'
    UNION ALL SELECT 'The Iceblade Sorcerer Shall Rule the World', 'TV', 2023, 'Ray White enrolls at an elite magic academy as a clumsy, ordinary student. In secret he is the Iceblade Sorcerer, the most powerful mage alive.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx148116-t6E73U8SJhYD.jpg', 'Cloud Hearts'
    UNION ALL SELECT 'My Love Story with Yamada-kun at Lv999', 'TV', 2023, 'Akane, freshly dumped by a boyfriend she met through an online game, meets the elite player Yamada in the same RPG. He turns out to care only about the game, while her feelings keep growing.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx154965-vZbBRjtmLp7S.jpg', 'Madhouse'
    UNION ALL SELECT 'Our Dating Story: The Experienced You and The Inexperienced Me', 'TV', 2023, 'Gloomy Ryuto loses a bet and confesses to the popular Runa, who says yes. Neither is as experienced as the other assumes, and they learn about dating together.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx154459-foR6BMJayEbi.jpg', 'ENGI'
) AS t
JOIN Studio st ON st.name = t.studio_name COLLATE utf8mb4_0900_ai_ci;

INSERT INTO Anime_Genre (anime_id, genre_id)
SELECT a.anime_id, g.genre_id
FROM (
    SELECT 'The Daily Life of the Immortal King' AS title, 'Adventure' AS genre_name
    UNION ALL SELECT 'The Daily Life of the Immortal King', 'Comedy'
    UNION ALL SELECT 'The Daily Life of the Immortal King', 'Fantasy'
    UNION ALL SELECT 'The Daily Life of the Immortal King', 'School'
    UNION ALL SELECT 'The Reincarnation of the Strongest Exorcist in Another World', 'Adventure'
    UNION ALL SELECT 'The Reincarnation of the Strongest Exorcist in Another World', 'Comedy'
    UNION ALL SELECT 'The Reincarnation of the Strongest Exorcist in Another World', 'Fantasy'
    UNION ALL SELECT 'The Reincarnation of the Strongest Exorcist in Another World', 'Isekai'
    UNION ALL SELECT 'I Got a Cheat Skill in Another World and Became Unrivaled in The Real World, Too', 'Action'
    UNION ALL SELECT 'I Got a Cheat Skill in Another World and Became Unrivaled in The Real World, Too', 'Fantasy'
    UNION ALL SELECT 'I Got a Cheat Skill in Another World and Became Unrivaled in The Real World, Too', 'Isekai'
    UNION ALL SELECT 'I Got a Cheat Skill in Another World and Became Unrivaled in The Real World, Too', 'Romance'
    UNION ALL SELECT 'I Got a Cheat Skill in Another World and Became Unrivaled in The Real World, Too', 'School'
    UNION ALL SELECT 'The Girl I Like Forgot Her Glasses', 'Comedy'
    UNION ALL SELECT 'The Girl I Like Forgot Her Glasses', 'Romance'
    UNION ALL SELECT 'The Girl I Like Forgot Her Glasses', 'School'
    UNION ALL SELECT 'The Girl I Like Forgot Her Glasses', 'Slice of Life'
    UNION ALL SELECT 'My Unique Skill Makes Me OP Even at Level 1', 'Action'
    UNION ALL SELECT 'My Unique Skill Makes Me OP Even at Level 1', 'Adventure'
    UNION ALL SELECT 'My Unique Skill Makes Me OP Even at Level 1', 'Comedy'
    UNION ALL SELECT 'My Unique Skill Makes Me OP Even at Level 1', 'Fantasy'
    UNION ALL SELECT 'My Unique Skill Makes Me OP Even at Level 1', 'Isekai'
    UNION ALL SELECT 'More Than a Married Couple, But Not Lovers', 'Comedy'
    UNION ALL SELECT 'More Than a Married Couple, But Not Lovers', 'Romance'
    UNION ALL SELECT 'More Than a Married Couple, But Not Lovers', 'School'
    UNION ALL SELECT 'More Than a Married Couple, But Not Lovers', 'Slice of Life'
    UNION ALL SELECT 'Seirei Gensouki: Spirit Chronicles', 'Action'
    UNION ALL SELECT 'Seirei Gensouki: Spirit Chronicles', 'Adventure'
    UNION ALL SELECT 'Seirei Gensouki: Spirit Chronicles', 'Fantasy'
    UNION ALL SELECT 'Seirei Gensouki: Spirit Chronicles', 'Isekai'
    UNION ALL SELECT 'Seirei Gensouki: Spirit Chronicles', 'Romance'
    UNION ALL SELECT 'The Iceblade Sorcerer Shall Rule the World', 'Action'
    UNION ALL SELECT 'The Iceblade Sorcerer Shall Rule the World', 'Fantasy'
    UNION ALL SELECT 'The Iceblade Sorcerer Shall Rule the World', 'Magic'
    UNION ALL SELECT 'The Iceblade Sorcerer Shall Rule the World', 'School'
    UNION ALL SELECT 'My Love Story with Yamada-kun at Lv999', 'Comedy'
    UNION ALL SELECT 'My Love Story with Yamada-kun at Lv999', 'Romance'
    UNION ALL SELECT 'Our Dating Story: The Experienced You and The Inexperienced Me', 'Comedy'
    UNION ALL SELECT 'Our Dating Story: The Experienced You and The Inexperienced Me', 'Romance'
    UNION ALL SELECT 'Our Dating Story: The Experienced You and The Inexperienced Me', 'School'
    UNION ALL SELECT 'Our Dating Story: The Experienced You and The Inexperienced Me', 'Slice of Life'
) AS t
JOIN Anime a ON a.title = t.title COLLATE utf8mb4_0900_ai_ci
JOIN Genre g ON g.genre_name = t.genre_name COLLATE utf8mb4_0900_ai_ci;

INSERT INTO Voice_Actor (name, language, agency, image_url)
VALUES
('Sun Lulu', 'Mandarin', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n165004-igGFMayFxQ0r.png'),
('Gu Jiangshan', 'Mandarin', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n188394-P1E3bsZsRUH7.png'),
('Titus Jin', 'Mandarin', 'Agency not listed', NULL),
('Guo Haoran', 'Mandarin', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n188390-UG7QLroWFFjx.png'),
('Yuichiro Umehara', 'Japanese', 'Agency not listed', NULL),
('Yumiri Hanamori', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n116543-ugu1HZWiQkqi.jpg'),
('Azumi Waki', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n119517-ggxWaTnTOrxW.jpg'),
('Nene Hieda', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n163903-22LPSYo8TEYU.png'),
('Kaori Maeda', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n126863-UhefvoqVWVbB.jpg'),
('Ai Kakuma', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n113511-F58Tk4OFKs1w.jpg'),
('Masahiro Itou', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n150456-88d5OFEmD4Sj.png'),
('Kentaro Tone', 'Japanese', 'Agency not listed', NULL),
('Rin Kusumi', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n245301-AXzBRil5Bs6d.png'),
('Kanon Takao', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n132283-QTBB7K8jTjXM.png'),
('Saori Onishi', 'Japanese', 'Agency not listed', NULL),
('Toshiki Masuda', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n107017-Jv96B9DBJOy9.png'),
('Akane Fujita', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n116155-5H5Dqe2oQyId.png'),
('Yuki Kuwahara', 'Japanese', 'Agency not listed', NULL),
('Iori Saeki', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n139844-zjqS38xT2FK4.png'),
('Nana Harumura', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n146382-kpKvi0ppF1Z0.jpg'),
('Rio Tsuchiya', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n198603-LYH3fSqCvtJ5.jpg'),
('Ayaka Fukuhara', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n117223-vZXqGnmQhUEO.png');

INSERT INTO `Character` (name, role_type, image_url, anime_id)
SELECT t.character_name, t.role_type, t.image_url, a.anime_id
FROM (
    SELECT 'Wang Ling' AS character_name, 'Protagonist' AS role_type, 'https://s4.anilist.co/file/anilistcdn/character/large/b188942-9ypZJN7MCFk2.png' AS image_url, 'The Daily Life of the Immortal King' AS anime_title
    UNION ALL SELECT 'Chen Chao', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b212565-GovSc38XAU6w.png', 'The Daily Life of the Immortal King'
    UNION ALL SELECT 'Zhuo Yi', 'Supporting', 'https://shikimori.one/system/characters/original/199053.jpg?1716850153', 'The Daily Life of the Immortal King'
    UNION ALL SELECT 'Wang Zukang', 'Supporting', 'https://shikimori.one/system/characters/original/212442.jpg?1718664405', 'The Daily Life of the Immortal King'
    UNION ALL SELECT 'Haruyoshi Kugano', 'Protagonist', NULL, 'The Reincarnation of the Strongest Exorcist in Another World'
    UNION ALL SELECT 'Seika Laipulog', 'Main', NULL, 'The Reincarnation of the Strongest Exorcist in Another World'
    UNION ALL SELECT 'Ifa', 'Main', NULL, 'The Reincarnation of the Strongest Exorcist in Another World'
    UNION ALL SELECT 'Amyu', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b283422-sQeTzokEtyZt.png', 'The Reincarnation of the Strongest Exorcist in Another World'
    UNION ALL SELECT 'Yuya Tenjo', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b192860-E2kX3ctHLf4g.jpg', 'I Got a Cheat Skill in Another World and Became Unrivaled in The Real World, Too'
    UNION ALL SELECT 'Kaori Hojo', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b192862-82vHVNphCQ4Y.jpg', 'I Got a Cheat Skill in Another World and Became Unrivaled in The Real World, Too'
    UNION ALL SELECT 'Lexia von Arselia', 'Main', 'https://shikimori.one/system/characters/original/215159.jpg?1718664494', 'I Got a Cheat Skill in Another World and Became Unrivaled in The Real World, Too'
    UNION ALL SELECT 'Luna', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b192859-HFlRh7EYFxhS.jpg', 'I Got a Cheat Skill in Another World and Became Unrivaled in The Real World, Too'
    UNION ALL SELECT 'Kaede Komura', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/n129903-HuR5Fc4gnY96.png', 'The Girl I Like Forgot Her Glasses'
    UNION ALL SELECT 'Ai Mie', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/n129904-TThqlHWM3gM7.png', 'The Girl I Like Forgot Her Glasses'
    UNION ALL SELECT 'Tokita', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b309626-Bbb9uECN31Y3.png', 'The Girl I Like Forgot Her Glasses'
    UNION ALL SELECT 'Ryota Sato', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b297410-MIL8NmHGe2Ud.jpg', 'My Unique Skill Makes Me OP Even at Level 1'
    UNION ALL SELECT 'Emily Brown', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b297412-MbIBvzJdIrLv.jpg', 'My Unique Skill Makes Me OP Even at Level 1'
    UNION ALL SELECT 'Alice Wonderland', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b309484-W09gI5sjQWiF.jpg', 'My Unique Skill Makes Me OP Even at Level 1'
    UNION ALL SELECT 'Celeste', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b309483-NEDm1tJ0j3AI.jpg', 'My Unique Skill Makes Me OP Even at Level 1'
    UNION ALL SELECT 'Jiro Yakuin', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b191673-eD8IFBOdAFv5.jpg', 'More Than a Married Couple, But Not Lovers'
    UNION ALL SELECT 'Akari Watanabe', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b191672-MozVAnqyv9oZ.png', 'More Than a Married Couple, But Not Lovers'
    UNION ALL SELECT 'Shiori Sakurazaka', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b273105-BUCVawntAuJF.png', 'More Than a Married Couple, But Not Lovers'
    UNION ALL SELECT 'Minami Tenjin', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b273110-bOOOQlI8VMrG.png', 'More Than a Married Couple, But Not Lovers'
    UNION ALL SELECT 'Rio', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b161679-A43aRquH2ATA.jpg', 'Seirei Gensouki: Spirit Chronicles'
    UNION ALL SELECT 'Celia Claire', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b161678-E8wQlmBbWuAa.png', 'Seirei Gensouki: Spirit Chronicles'
    UNION ALL SELECT 'Aishia', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b197388-V0I9xcMuw2Ks.jpg', 'Seirei Gensouki: Spirit Chronicles'
    UNION ALL SELECT 'Latifa', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b161677-k6Z7RdKM6yL5.png', 'Seirei Gensouki: Spirit Chronicles'
    UNION ALL SELECT 'Ray White', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b288007-QpoN6YVsVkW1.jpg', 'The Iceblade Sorcerer Shall Rule the World'
    UNION ALL SELECT 'Amelia Rose', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b288008-DzS0IEBKTpn0.jpg', 'The Iceblade Sorcerer Shall Rule the World'
    UNION ALL SELECT 'Elisa Griffith', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b288009-1DOMkf6QWl1X.png', 'The Iceblade Sorcerer Shall Rule the World'
    UNION ALL SELECT 'Rebecca Bradley', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b292025-KAuekQApoAgm.png', 'The Iceblade Sorcerer Shall Rule the World'
    UNION ALL SELECT 'Akane Kinoshita', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b197172-MfY8D8sSMjHy.png', 'My Love Story with Yamada-kun at Lv999'
    UNION ALL SELECT 'Akito Yamada', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b197173-t2KNplNgpQV6.png', 'My Love Story with Yamada-kun at Lv999'
    UNION ALL SELECT 'Runa Sasaki', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b199120-cC3hg83DYcto.png', 'My Love Story with Yamada-kun at Lv999'
    UNION ALL SELECT 'Yukari Tsubaki', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b300523-RRgXKilKngPF.jpg', 'My Love Story with Yamada-kun at Lv999'
    UNION ALL SELECT 'Ryuto Kashima', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b263824-b78Bn8aYLMoW.png', 'Our Dating Story: The Experienced You and The Inexperienced Me'
    UNION ALL SELECT 'Runa Shirakawa', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b263823-A2kH5dpddT44.png', 'Our Dating Story: The Experienced You and The Inexperienced Me'
    UNION ALL SELECT 'Maria Kurose', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b309663-KmEvIDDDPNAJ.png', 'Our Dating Story: The Experienced You and The Inexperienced Me'
    UNION ALL SELECT 'Nikoru Yamana', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b309664-Pdz44p9IV3RZ.png', 'Our Dating Story: The Experienced You and The Inexperienced Me'
) AS t
JOIN Anime a ON a.title = t.anime_title COLLATE utf8mb4_0900_ai_ci;

INSERT INTO Voice (voice_actor_id, character_id, role_priority)
SELECT va.voice_actor_id, c.character_id, t.role_priority
FROM (
    SELECT 'Sun Lulu' AS actor_name, 'Wang Ling' AS character_name, 'The Daily Life of the Immortal King' AS anime_title, 'Main' AS role_priority
    UNION ALL SELECT 'Gu Jiangshan', 'Chen Chao', 'The Daily Life of the Immortal King', 'Main'
    UNION ALL SELECT 'Titus Jin', 'Zhuo Yi', 'The Daily Life of the Immortal King', 'Supporting'
    UNION ALL SELECT 'Guo Haoran', 'Wang Zukang', 'The Daily Life of the Immortal King', 'Supporting'
    UNION ALL SELECT 'Yuichiro Umehara', 'Haruyoshi Kugano', 'The Reincarnation of the Strongest Exorcist in Another World', 'Main'
    UNION ALL SELECT 'Yumiri Hanamori', 'Seika Laipulog', 'The Reincarnation of the Strongest Exorcist in Another World', 'Main'
    UNION ALL SELECT 'Azumi Waki', 'Ifa', 'The Reincarnation of the Strongest Exorcist in Another World', 'Main'
    UNION ALL SELECT 'Nene Hieda', 'Amyu', 'The Reincarnation of the Strongest Exorcist in Another World', 'Supporting'
    UNION ALL SELECT 'Yoshitsugu Matsuoka', 'Yuya Tenjo', 'I Got a Cheat Skill in Another World and Became Unrivaled in The Real World, Too', 'Main'
    UNION ALL SELECT 'Akari Kito', 'Kaori Hojo', 'I Got a Cheat Skill in Another World and Became Unrivaled in The Real World, Too', 'Main'
    UNION ALL SELECT 'Kaori Maeda', 'Lexia von Arselia', 'I Got a Cheat Skill in Another World and Became Unrivaled in The Real World, Too', 'Main'
    UNION ALL SELECT 'Ai Kakuma', 'Luna', 'I Got a Cheat Skill in Another World and Became Unrivaled in The Real World, Too', 'Supporting'
    UNION ALL SELECT 'Masahiro Itou', 'Kaede Komura', 'The Girl I Like Forgot Her Glasses', 'Main'
    UNION ALL SELECT 'Shion Wakayama', 'Ai Mie', 'The Girl I Like Forgot Her Glasses', 'Main'
    UNION ALL SELECT 'Kentaro Tone', 'Tokita', 'The Girl I Like Forgot Her Glasses', 'Supporting'
    UNION ALL SELECT 'Kaito Ishikawa', 'Ryota Sato', 'My Unique Skill Makes Me OP Even at Level 1', 'Main'
    UNION ALL SELECT 'Rin Kusumi', 'Emily Brown', 'My Unique Skill Makes Me OP Even at Level 1', 'Main'
    UNION ALL SELECT 'Kanon Takao', 'Alice Wonderland', 'My Unique Skill Makes Me OP Even at Level 1', 'Supporting'
    UNION ALL SELECT 'Saori Onishi', 'Celeste', 'My Unique Skill Makes Me OP Even at Level 1', 'Supporting'
    UNION ALL SELECT 'Seiichiro Yamashita', 'Jiro Yakuin', 'More Than a Married Couple, But Not Lovers', 'Main'
    UNION ALL SELECT 'Saori Onishi', 'Akari Watanabe', 'More Than a Married Couple, But Not Lovers', 'Main'
    UNION ALL SELECT 'Saki Miyashita', 'Shiori Sakurazaka', 'More Than a Married Couple, But Not Lovers', 'Main'
    UNION ALL SELECT 'Toshiki Masuda', 'Minami Tenjin', 'More Than a Married Couple, But Not Lovers', 'Supporting'
    UNION ALL SELECT 'Yoshitsugu Matsuoka', 'Rio', 'Seirei Gensouki: Spirit Chronicles', 'Main'
    UNION ALL SELECT 'Akane Fujita', 'Celia Claire', 'Seirei Gensouki: Spirit Chronicles', 'Main'
    UNION ALL SELECT 'Yuki Kuwahara', 'Aishia', 'Seirei Gensouki: Spirit Chronicles', 'Main'
    UNION ALL SELECT 'Tomori Kusunoki', 'Latifa', 'Seirei Gensouki: Spirit Chronicles', 'Supporting'
    UNION ALL SELECT 'Junya Enoki', 'Ray White', 'The Iceblade Sorcerer Shall Rule the World', 'Main'
    UNION ALL SELECT 'Iori Saeki', 'Amelia Rose', 'The Iceblade Sorcerer Shall Rule the World', 'Main'
    UNION ALL SELECT 'Nana Harumura', 'Elisa Griffith', 'The Iceblade Sorcerer Shall Rule the World', 'Main'
    UNION ALL SELECT 'Azumi Waki', 'Rebecca Bradley', 'The Iceblade Sorcerer Shall Rule the World', 'Supporting'
    UNION ALL SELECT 'Inori Minase', 'Akane Kinoshita', 'My Love Story with Yamada-kun at Lv999', 'Main'
    UNION ALL SELECT 'Koki Uchiyama', 'Akito Yamada', 'My Love Story with Yamada-kun at Lv999', 'Main'
    UNION ALL SELECT 'Ai Kakuma', 'Runa Sasaki', 'My Love Story with Yamada-kun at Lv999', 'Supporting'
    UNION ALL SELECT 'Rio Tsuchiya', 'Yukari Tsubaki', 'My Love Story with Yamada-kun at Lv999', 'Supporting'
    UNION ALL SELECT 'Natsuki Hanae', 'Ryuto Kashima', 'Our Dating Story: The Experienced You and The Inexperienced Me', 'Main'
    UNION ALL SELECT 'Saori Onishi', 'Runa Shirakawa', 'Our Dating Story: The Experienced You and The Inexperienced Me', 'Main'
    UNION ALL SELECT 'Aoi Koga', 'Maria Kurose', 'Our Dating Story: The Experienced You and The Inexperienced Me', 'Supporting'
    UNION ALL SELECT 'Ayaka Fukuhara', 'Nikoru Yamana', 'Our Dating Story: The Experienced You and The Inexperienced Me', 'Supporting'
) AS t
JOIN Voice_Actor va ON va.name = t.actor_name COLLATE utf8mb4_0900_ai_ci
JOIN Anime a        ON a.title = t.anime_title COLLATE utf8mb4_0900_ai_ci
JOIN `Character` c  ON c.name = t.character_name COLLATE utf8mb4_0900_ai_ci AND c.anime_id = a.anime_id;

-- ------------------------------------------------------------
-- 10d. EXTRA CATALOGUE, BATCH 3 (10 more titles from Anime_List.txt)
--      Studio, release year and voice cast were looked up online for each title.
--      * New studios: founded_year values are approximate (not verified).
--      * poster_url / image_url are NULL; run fetch_posters.js and
--        fetch_characters.js afterwards (they only fill what is still empty).
-- ------------------------------------------------------------

INSERT INTO Studio (name, founded_year) VALUES
('EMT Squared', 2012),
('Bibury Animation Studios', 2016),
('Staple Entertainment', 2012),
('A.C.G.T.', 1993),
('Okuruto Noboru', 2018);

INSERT INTO Anime (title, release_type, release_year, synopsis, poster_url, studio_id, admin_id)
SELECT t.title, t.release_type, t.release_year, t.synopsis, t.poster_url, st.studio_id, @seed_admin
FROM (
    SELECT 'The Greatest Demon Lord Is Reborn as a Typical Nobody' AS title, 'TV' AS release_type, 2022 AS release_year, 'The most powerful demon lord in history, bored after uniting the world, reincarnates three thousand years later as an ordinary villager named Ard, but his hidden power keeps drawing everyone''s attention.' AS synopsis, 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx130586-vzoz4X37RZwc.jpg' AS poster_url, 'Silver Link' AS studio_name
    UNION ALL SELECT 'Assassin''s Pride', 'TV', 2019, 'A young assassin is sent to tutor a noble girl who has no mana, with secret orders to kill her if she shows no talent, but he decides to bet his pride on her instead.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx104722-XVscwgdGzfnO.jpg', 'EMT Squared'
    UNION ALL SELECT 'So I''m a Spider, So What?', 'TV', 2021, 'An ordinary high-school girl is reincarnated as a weak spider monster in a dangerous labyrinth and has to survive with only her human knowledge and a very positive attitude.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx103632-2wsy9wFUdm1C.jpg', 'Millepensee'
    UNION ALL SELECT 'The 100 Girlfriends Who Really, Really, Really, Really, Really Love You', 'TV', 2023, 'After being rejected by 100 girls, a boy prays to a love god who promises him one hundred destined girlfriends, with the catch that they will die if he does not love them back.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx162694-QFBei5pbjSh8.png', 'Bibury Animation Studios'
    UNION ALL SELECT 'My Stepmom''s Daughter Is My Ex', 'TV', 2022, 'Two classmates who broke up in middle school discover that their parents have just married, so they now live under one roof as stepsiblings and each insists on being the older one.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx136934-BXmmENtggiHr.jpg', 'Project No.9'
    UNION ALL SELECT 'The Strongest Sage with the Weakest Crest', 'TV', 2022, 'The world''s greatest sage reincarnates 5,000 years in the future, only to find that magic has declined badly, and sets out to prove he is still the strongest despite a crest everyone calls a failure.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx129191-F80AgCUP79yE.jpg', 'J.C.Staff'
    UNION ALL SELECT 'Am I Actually the Strongest?', 'TV', 2023, 'A shut-in reborn as a prince is abandoned in a forest for his low magic level, not knowing the reincarnation goddess has quietly given him a thousand times the normal amount of magic.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx154391-IEyLPkJBsMxO.jpg', 'Staple Entertainment'
    UNION ALL SELECT 'Berserk of Gluttony', 'TV', 2023, 'A young man cursed with the useless skill Gluttony, which leaves him permanently starving, discovers he can devour the strength and souls of monsters and people and grow without limit.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx156039-JnepQcVxXLLW.jpg', 'A.C.G.T.'
    UNION ALL SELECT 'ReLIFE', 'TV', 2016, 'A 27-year-old unemployed man joins an experiment where a pill makes him look 17 again, and he returns to high school for a year to rebuild his life.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx21049-4AHSLeiDE9eg.png', 'TMS Entertainment'
    UNION ALL SELECT 'My Instant Death Ability Is So Overpowered', 'TV', 2024, 'A class trip ends with a whole class summoned to another world, where a boy who can kill anything just by thinking about it quietly protects the one companion he cares about.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx158028-gQ2vnz7LEb0E.jpg', 'Okuruto Noboru'
) AS t
JOIN Studio st ON st.name = t.studio_name COLLATE utf8mb4_0900_ai_ci;

INSERT INTO Anime_Genre (anime_id, genre_id)
SELECT a.anime_id, g.genre_id
FROM (
    SELECT 'The Greatest Demon Lord Is Reborn as a Typical Nobody' AS title, 'Action' AS genre_name
    UNION ALL SELECT 'The Greatest Demon Lord Is Reborn as a Typical Nobody', 'Comedy'
    UNION ALL SELECT 'The Greatest Demon Lord Is Reborn as a Typical Nobody', 'Demons'
    UNION ALL SELECT 'The Greatest Demon Lord Is Reborn as a Typical Nobody', 'Fantasy'
    UNION ALL SELECT 'The Greatest Demon Lord Is Reborn as a Typical Nobody', 'School'
    UNION ALL SELECT 'Assassin''s Pride', 'Action'
    UNION ALL SELECT 'Assassin''s Pride', 'Fantasy'
    UNION ALL SELECT 'Assassin''s Pride', 'Magic'
    UNION ALL SELECT 'Assassin''s Pride', 'School'
    UNION ALL SELECT 'So I''m a Spider, So What?', 'Action'
    UNION ALL SELECT 'So I''m a Spider, So What?', 'Adventure'
    UNION ALL SELECT 'So I''m a Spider, So What?', 'Comedy'
    UNION ALL SELECT 'So I''m a Spider, So What?', 'Fantasy'
    UNION ALL SELECT 'So I''m a Spider, So What?', 'Isekai'
    UNION ALL SELECT 'The 100 Girlfriends Who Really, Really, Really, Really, Really Love You', 'Comedy'
    UNION ALL SELECT 'The 100 Girlfriends Who Really, Really, Really, Really, Really Love You', 'Fantasy'
    UNION ALL SELECT 'The 100 Girlfriends Who Really, Really, Really, Really, Really Love You', 'Romance'
    UNION ALL SELECT 'The 100 Girlfriends Who Really, Really, Really, Really, Really Love You', 'School'
    UNION ALL SELECT 'The 100 Girlfriends Who Really, Really, Really, Really, Really Love You', 'Supernatural'
    UNION ALL SELECT 'My Stepmom''s Daughter Is My Ex', 'Comedy'
    UNION ALL SELECT 'My Stepmom''s Daughter Is My Ex', 'Romance'
    UNION ALL SELECT 'My Stepmom''s Daughter Is My Ex', 'School'
    UNION ALL SELECT 'My Stepmom''s Daughter Is My Ex', 'Slice of Life'
    UNION ALL SELECT 'The Strongest Sage with the Weakest Crest', 'Action'
    UNION ALL SELECT 'The Strongest Sage with the Weakest Crest', 'Fantasy'
    UNION ALL SELECT 'The Strongest Sage with the Weakest Crest', 'Isekai'
    UNION ALL SELECT 'The Strongest Sage with the Weakest Crest', 'Magic'
    UNION ALL SELECT 'Am I Actually the Strongest?', 'Action'
    UNION ALL SELECT 'Am I Actually the Strongest?', 'Adventure'
    UNION ALL SELECT 'Am I Actually the Strongest?', 'Comedy'
    UNION ALL SELECT 'Am I Actually the Strongest?', 'Fantasy'
    UNION ALL SELECT 'Am I Actually the Strongest?', 'Isekai'
    UNION ALL SELECT 'Berserk of Gluttony', 'Action'
    UNION ALL SELECT 'Berserk of Gluttony', 'Adventure'
    UNION ALL SELECT 'Berserk of Gluttony', 'Fantasy'
    UNION ALL SELECT 'Berserk of Gluttony', 'Supernatural'
    UNION ALL SELECT 'ReLIFE', 'Comedy'
    UNION ALL SELECT 'ReLIFE', 'Drama'
    UNION ALL SELECT 'ReLIFE', 'Romance'
    UNION ALL SELECT 'ReLIFE', 'School'
    UNION ALL SELECT 'My Instant Death Ability Is So Overpowered', 'Action'
    UNION ALL SELECT 'My Instant Death Ability Is So Overpowered', 'Adventure'
    UNION ALL SELECT 'My Instant Death Ability Is So Overpowered', 'Comedy'
    UNION ALL SELECT 'My Instant Death Ability Is So Overpowered', 'Fantasy'
    UNION ALL SELECT 'My Instant Death Ability Is So Overpowered', 'Isekai'
) AS t
JOIN Anime a ON a.title = t.title COLLATE utf8mb4_0900_ai_ci
JOIN Genre g ON g.genre_name = t.genre_name COLLATE utf8mb4_0900_ai_ci;

INSERT INTO Voice_Actor (name, language, agency, image_url)
VALUES
('Toshinari Fukamachi', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n120290-3BgvVA3SK518.png'),
('Wakana Maruoka', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n191136-8yc5pWw99zrS.png'),
('Hina Yomiya', 'Japanese', 'Agency not listed', NULL),
('Ayaka Ohashi', 'Japanese', 'Agency not listed', NULL),
('Mie Sonozaki', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95602-kU7d6TvluxWB.jpg'),
('Wataru Kato', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n145234-wpbiwYFtVCWT.png'),
('Ikumi Hasegawa', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n132768-r4FwpBpHnRtZ.png'),
('Nina Tamaki', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n153100-CBfjkKYublBA.png'),
('Shiori Izawa', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n111453-7fe0B5uogy3Z.png'),
('Ayaka Shimizu', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n104108-UXiBJxnycHhL.png'),
('Wakana Kuramochi', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n224605-hnWbaMungUK8.jpg'),
('Tomokazu Seki', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95001-vm0RtZhmlzhK.png'),
('Hisako Tojo', 'Japanese', 'Agency not listed', NULL),
('Misato Matsuoka', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n149680-3Rfw8Ji2wyHo.jpg'),
('Tomoko Kaneda', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95272-qfGnqI0gkKK5.png'),
('Yui Horie', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95028-MHT1m3E5wGZx.png');

INSERT INTO `Character` (name, role_type, image_url, anime_id)
SELECT t.character_name, t.role_type, t.image_url, a.anime_id
FROM (
    SELECT 'Ard Meteor' AS character_name, 'Protagonist' AS role_type, 'https://s4.anilist.co/file/anilistcdn/character/large/b152259-QQQuLvQlIgCS.jpg' AS image_url, 'The Greatest Demon Lord Is Reborn as a Typical Nobody' AS anime_title
    UNION ALL SELECT 'Ireena Lilestein', 'Main', NULL, 'The Greatest Demon Lord Is Reborn as a Typical Nobody'
    UNION ALL SELECT 'Ginny', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b152258-4ET1kkCidvCj.jpg', 'The Greatest Demon Lord Is Reborn as a Typical Nobody'
    UNION ALL SELECT 'Sylphy Marheaven', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b259582-HcWdMIAE6Zie.png', 'The Greatest Demon Lord Is Reborn as a Typical Nobody'
    UNION ALL SELECT 'Olivia Marheaven', 'Supporting', NULL, 'The Greatest Demon Lord Is Reborn as a Typical Nobody'
    UNION ALL SELECT 'Kufa Vampir', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b140830-JWG64GmPK2L1.png', 'Assassin''s Pride'
    UNION ALL SELECT 'Melida Angel', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b140828-wb6c1v0Dh1zG.png', 'Assassin''s Pride'
    UNION ALL SELECT 'Elise Angel', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b140829-tDVzHo2wtpzg.png', 'Assassin''s Pride'
    UNION ALL SELECT 'Nerva Martillo', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b146218-TrpxOC8apJ7B.jpg', 'Assassin''s Pride'
    UNION ALL SELECT 'Kumoko', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b122124-6ymNNXYfvyXO.png', 'So I''m a Spider, So What?'
    UNION ALL SELECT 'Schlain Zagan Analeit', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b130487-zAL7NaUpGWI7.png', 'So I''m a Spider, So What?'
    UNION ALL SELECT 'Katia', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b130479-Dh5O2TiZ1WPA.png', 'So I''m a Spider, So What?'
    UNION ALL SELECT 'Hugo Baint Renxandt', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/n130491-VV3AQMTbLHoo.png', 'So I''m a Spider, So What?'
    UNION ALL SELECT 'Sue', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b130486-yfrr3oQv4a3I.jpg', 'So I''m a Spider, So What?'
    UNION ALL SELECT 'Rentaro Aijo', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b173758-AoqioODV01ki.png', 'The 100 Girlfriends Who Really, Really, Really, Really, Really Love You'
    UNION ALL SELECT 'Hakari Hanazono', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b173759-Bu2KIzM1JELG.png', 'The 100 Girlfriends Who Really, Really, Really, Really, Really Love You'
    UNION ALL SELECT 'Karane Inda', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b173760-Gj3fK5VpbpT3.png', 'The 100 Girlfriends Who Really, Really, Really, Really, Really Love You'
    UNION ALL SELECT 'Nano Eiai', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b173762-bmdMGoIMVz2E.png', 'The 100 Girlfriends Who Really, Really, Really, Really, Really Love You'
    UNION ALL SELECT 'Mizuto Irido', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b214058-EbLj55cZ0HZJ.png', 'My Stepmom''s Daughter Is My Ex'
    UNION ALL SELECT 'Yume Irido', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b214056-UhrqQdA1xUoW.png', 'My Stepmom''s Daughter Is My Ex'
    UNION ALL SELECT 'Akatsuki Minami', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b214061-I8kIybfLoIEj.png', 'My Stepmom''s Daughter Is My Ex'
    UNION ALL SELECT 'Isana Higashira', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b214057-JwUkweAAYw4q.png', 'My Stepmom''s Daughter Is My Ex'
    UNION ALL SELECT 'Mathias Hildesheimer', 'Protagonist', 'https://shikimori.one/system/characters/original/157409.jpg?1712063705', 'The Strongest Sage with the Weakest Crest'
    UNION ALL SELECT 'Lurie Aventrot', 'Main', 'https://shikimori.one/system/characters/original/157412.jpg?1712063716', 'The Strongest Sage with the Weakest Crest'
    UNION ALL SELECT 'Arma Lepsius', 'Main', NULL, 'The Strongest Sage with the Weakest Crest'
    UNION ALL SELECT 'Iris', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b201538-KJ2lLvuf2Pde.png', 'The Strongest Sage with the Weakest Crest'
    UNION ALL SELECT 'Haruto Zenfis', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b303772-rSvkP3n9pPQ0.png', 'Am I Actually the Strongest?'
    UNION ALL SELECT 'Charlotte Zenfis', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b303773-F8amFENgu0T7.jpg', 'Am I Actually the Strongest?'
    UNION ALL SELECT 'Flay', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b303774-PrJva4wG3zJS.jpg', 'Am I Actually the Strongest?'
    UNION ALL SELECT 'Liza', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b313050-nTO2LEK0nPcI.png', 'Am I Actually the Strongest?'
    UNION ALL SELECT 'Fate Graphite', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b161604-hezqQ1djBJTb.jpg', 'Berserk of Gluttony'
    UNION ALL SELECT 'Greed', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b300703-d7MFbGrtBAOW.png', 'Berserk of Gluttony'
    UNION ALL SELECT 'Roxy Heart', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b161605-YeU1V4XwhwgN.jpg', 'Berserk of Gluttony'
    UNION ALL SELECT 'Myne', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b312053-oSnlDhSjpm1k.png', 'Berserk of Gluttony'
    UNION ALL SELECT 'Arata Kaizaki', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b89425-vLPRybM1gNa7.png', 'ReLIFE'
    UNION ALL SELECT 'Chizuru Hishiro', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b89426-9VS3dWDKDs4v.jpg', 'ReLIFE'
    UNION ALL SELECT 'Ryo Yoake', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b89427-1maEZa0szSC9.jpg', 'ReLIFE'
    UNION ALL SELECT 'Rena Kariu', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b89632-vwI8zFb4zB9m.jpg', 'ReLIFE'
    UNION ALL SELECT 'Yogiri Takatou', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b192973-GUp5Fy8sv1a6.png', 'My Instant Death Ability Is So Overpowered'
    UNION ALL SELECT 'Tomochika Dannoura', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b192974-zEeI0URooaXR.png', 'My Instant Death Ability Is So Overpowered'
    UNION ALL SELECT 'Mokomoko Dannoura', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b316945-hD3GzIbkeSsi.png', 'My Instant Death Ability Is So Overpowered'
    UNION ALL SELECT 'Sion', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b316946-Tn9nDmG5vYAZ.png', 'My Instant Death Ability Is So Overpowered'
) AS t
JOIN Anime a ON a.title = t.anime_title COLLATE utf8mb4_0900_ai_ci;

INSERT INTO Voice (voice_actor_id, character_id, role_priority)
SELECT va.voice_actor_id, c.character_id, t.role_priority
FROM (
    SELECT 'Toshinari Fukamachi' AS actor_name, 'Ard Meteor' AS character_name, 'The Greatest Demon Lord Is Reborn as a Typical Nobody' AS anime_title, 'Main' AS role_priority
    UNION ALL SELECT 'Wakana Maruoka', 'Ireena Lilestein', 'The Greatest Demon Lord Is Reborn as a Typical Nobody', 'Main'
    UNION ALL SELECT 'Hina Yomiya', 'Ginny', 'The Greatest Demon Lord Is Reborn as a Typical Nobody', 'Main'
    UNION ALL SELECT 'Ayaka Ohashi', 'Sylphy Marheaven', 'The Greatest Demon Lord Is Reborn as a Typical Nobody', 'Supporting'
    UNION ALL SELECT 'Mie Sonozaki', 'Olivia Marheaven', 'The Greatest Demon Lord Is Reborn as a Typical Nobody', 'Supporting'
    UNION ALL SELECT 'Yuki Ono', 'Kufa Vampir', 'Assassin''s Pride', 'Main'
    UNION ALL SELECT 'Tomori Kusunoki', 'Melida Angel', 'Assassin''s Pride', 'Main'
    UNION ALL SELECT 'Yui Ishikawa', 'Elise Angel', 'Assassin''s Pride', 'Main'
    UNION ALL SELECT 'Ayane Sakura', 'Nerva Martillo', 'Assassin''s Pride', 'Supporting'
    UNION ALL SELECT 'Aoi Yuuki', 'Kumoko', 'So I''m a Spider, So What?', 'Main'
    UNION ALL SELECT 'Shun Horie', 'Schlain Zagan Analeit', 'So I''m a Spider, So What?', 'Main'
    UNION ALL SELECT 'Nao Toyama', 'Katia', 'So I''m a Spider, So What?', 'Main'
    UNION ALL SELECT 'Kaito Ishikawa', 'Hugo Baint Renxandt', 'So I''m a Spider, So What?', 'Supporting'
    UNION ALL SELECT 'Yui Ogura', 'Sue', 'So I''m a Spider, So What?', 'Supporting'
    UNION ALL SELECT 'Wataru Kato', 'Rentaro Aijo', 'The 100 Girlfriends Who Really, Really, Really, Really, Really Love You', 'Main'
    UNION ALL SELECT 'Kaede Hondo', 'Hakari Hanazono', 'The 100 Girlfriends Who Really, Really, Really, Really, Really Love You', 'Main'
    UNION ALL SELECT 'Miyu Tomita', 'Karane Inda', 'The 100 Girlfriends Who Really, Really, Really, Really, Really Love You', 'Main'
    UNION ALL SELECT 'Asami Seto', 'Nano Eiai', 'The 100 Girlfriends Who Really, Really, Really, Really, Really Love You', 'Main'
    UNION ALL SELECT 'Hiro Shimono', 'Mizuto Irido', 'My Stepmom''s Daughter Is My Ex', 'Main'
    UNION ALL SELECT 'Rina Hidaka', 'Yume Irido', 'My Stepmom''s Daughter Is My Ex', 'Main'
    UNION ALL SELECT 'Ikumi Hasegawa', 'Akatsuki Minami', 'My Stepmom''s Daughter Is My Ex', 'Supporting'
    UNION ALL SELECT 'Miyu Tomita', 'Isana Higashira', 'My Stepmom''s Daughter Is My Ex', 'Supporting'
    UNION ALL SELECT 'Nina Tamaki', 'Mathias Hildesheimer', 'The Strongest Sage with the Weakest Crest', 'Main'
    UNION ALL SELECT 'Sayumi Suzushiro', 'Lurie Aventrot', 'The Strongest Sage with the Weakest Crest', 'Main'
    UNION ALL SELECT 'Haruka Shiraishi', 'Arma Lepsius', 'The Strongest Sage with the Weakest Crest', 'Main'
    UNION ALL SELECT 'Shiori Izawa', 'Iris', 'The Strongest Sage with the Weakest Crest', 'Supporting'
    UNION ALL SELECT 'Ayumu Murase', 'Haruto Zenfis', 'Am I Actually the Strongest?', 'Main'
    UNION ALL SELECT 'Atsumi Tanezaki', 'Charlotte Zenfis', 'Am I Actually the Strongest?', 'Main'
    UNION ALL SELECT 'Ayaka Shimizu', 'Flay', 'Am I Actually the Strongest?', 'Main'
    UNION ALL SELECT 'Wakana Kuramochi', 'Liza', 'Am I Actually the Strongest?', 'Supporting'
    UNION ALL SELECT 'Ryota Ohsaka', 'Fate Graphite', 'Berserk of Gluttony', 'Main'
    UNION ALL SELECT 'Tomokazu Seki', 'Greed', 'Berserk of Gluttony', 'Main'
    UNION ALL SELECT 'Hisako Tojo', 'Roxy Heart', 'Berserk of Gluttony', 'Main'
    UNION ALL SELECT 'Misato Matsuoka', 'Myne', 'Berserk of Gluttony', 'Supporting'
    UNION ALL SELECT 'Kensho Ono', 'Arata Kaizaki', 'ReLIFE', 'Main'
    UNION ALL SELECT 'Ai Kayano', 'Chizuru Hishiro', 'ReLIFE', 'Main'
    UNION ALL SELECT 'Ryohei Kimura', 'Ryo Yoake', 'ReLIFE', 'Main'
    UNION ALL SELECT 'Haruka Tomatsu', 'Rena Kariu', 'ReLIFE', 'Supporting'
    UNION ALL SELECT 'Koki Uchiyama', 'Yogiri Takatou', 'My Instant Death Ability Is So Overpowered', 'Main'
    UNION ALL SELECT 'Miyu Tomita', 'Tomochika Dannoura', 'My Instant Death Ability Is So Overpowered', 'Main'
    UNION ALL SELECT 'Tomoko Kaneda', 'Mokomoko Dannoura', 'My Instant Death Ability Is So Overpowered', 'Main'
    UNION ALL SELECT 'Yui Horie', 'Sion', 'My Instant Death Ability Is So Overpowered', 'Supporting'
) AS t
JOIN Voice_Actor va ON va.name = t.actor_name COLLATE utf8mb4_0900_ai_ci
JOIN Anime a        ON a.title = t.anime_title COLLATE utf8mb4_0900_ai_ci
JOIN `Character` c  ON c.name = t.character_name COLLATE utf8mb4_0900_ai_ci AND c.anime_id = a.anime_id;

-- ------------------------------------------------------------
-- 10e. EXTRA CATALOGUE, BATCH 4 (10 more titles from Anime_List.txt) + STUDIO STAFF
--      Studio, release year and voice cast were looked up online for each title.
--      * Staff = real directors / character designers / series composers credited
--        on these titles, filed under the studio that made them. E-mails are
--        PLACEHOLDERS on the reserved .example domain (real addresses are unknown).
--      * New studios: founded_year values are approximate (not verified).
--      * poster_url / image_url are NULL; run fetch_posters.js and
--        fetch_characters.js afterwards (they only fill what is still empty).
-- ------------------------------------------------------------

INSERT INTO Studio (name, founded_year) VALUES
('Tsumugi Akita Anime Lab', 2018),
('Passione', 2008),
('Diomedea', 2002);

INSERT INTO Anime (title, release_type, release_year, synopsis, poster_url, studio_id, admin_id)
SELECT t.title, t.release_type, t.release_year, t.synopsis, t.poster_url, st.studio_id, @seed_admin
FROM (
    SELECT 'Bottom-Tier Character Tomozaki' AS title, 'TV' AS release_type, 2021 AS release_year, 'A boy who is one of Japan''s best online gamers but a failure at real life is coached by the school''s perfect girl, who treats everyday life as a game that can be learned.' AS synopsis, 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx112443-UVB1oKdblsIx.jpg' AS poster_url, 'Project No.9' AS studio_name
    UNION ALL SELECT 'Girlfriend, Girlfriend', 'TV', 2021, 'A boy who finally gets together with his childhood crush receives a confession from another girl and, unable to choose, asks his girlfriend for permission to date them both.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx126192-3fFbZJFSwrHH.jpg', 'Tezuka Productions'
    UNION ALL SELECT 'The Wrong Way to Use Healing Magic', 'TV', 2024, 'An ordinary high schooler is dragged along when two classmates are summoned to another world, then learns he can use rare healing magic and is forced into a brutal training regimen by a rescue squad.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx137908-50af3lKVbst2.jpg', 'Shin-Ei Animation'
    UNION ALL SELECT 'Ragna Crimson', 'TV', 2023, 'A low-ranked dragon hunter whose dreams were shattered by an attack from the deadliest dragon teams up with a mysterious man named Crimson, who has sworn to wipe out the dragons menacing the world.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx146493-bThyDJ4ZmbfV.jpg', 'Silver Link'
    UNION ALL SELECT 'Shangri-La Frontier', 'TV', 2023, 'A gamer who loves hunting terrible "trash" games jumps into the world''s biggest VR game, Shangri-La Frontier, and uses his obsessive min-maxing to become a powerful player.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx151970-xtIx3VqEk02X.jpg', 'C2C'
    UNION ALL SELECT 'Studio Apartment, Good Lighting, Angel Included', 'TV', 2024, 'A high schooler who lives alone in a studio apartment finds a pure and sweet girl called Towa on his balcony, and she turns out to be an angel from Heaven.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx169927-3FwBuKn4x5LL.jpg', 'Okuruto Noboru'
    UNION ALL SELECT 'Chillin'' in Another World with Level 2 Super Cheat Powers', 'TV', 2024, 'A merchant summoned as a hero candidate is rejected for his dismal stats and left in a remote corner of the kingdom, where he discovers that he gains cheat-level power as soon as he reaches level two.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx170130-tvhn13WYQ2qM.jpg', 'J.C.Staff'
    UNION ALL SELECT 'I Was Reincarnated as the 7th Prince So I Can Take My Time Perfecting My Magical Ability', 'TV', 2024, 'A sorcerer who was forced to reincarnate is reborn as Lloyd, seventh prince of the Kingdom of Saloum, with an excellent magical bloodline and enormous mana, and decides to spend his new life studying magic at his own pace.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx156415-zwP9deA786S1.jpg', 'Tsumugi Akita Anime Lab'
    UNION ALL SELECT 'The Demon Sword Master of Excalibur Academy', 'TV', 2023, 'A Dark Lord awakens from a thousand years of stasis in the body of a ten-year-old boy and enrolls in Excalibur Academy, where students are trained to fight the Voids that nearly exterminated humanity.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx140501-pXY8yUDScfHS.jpg', 'Passione'
    UNION ALL SELECT 'Parallel World Pharmacy', 'TV', 2022, 'A pharmacologist who died from overwork is reborn in a medieval parallel Europe as Falma de Medicis, a royal pharmacist''s son who uses his modern knowledge and special abilities to make effective medicine available to everyone.', 'https://s4.anilist.co/file/anilistcdn/media/anime/cover/large/bx136707-StRFbEwZT7q5.jpg', 'Diomedea'
) AS t
JOIN Studio st ON st.name = t.studio_name COLLATE utf8mb4_0900_ai_ci;

INSERT INTO Anime_Genre (anime_id, genre_id)
SELECT a.anime_id, g.genre_id
FROM (
    SELECT 'Bottom-Tier Character Tomozaki' AS title, 'Comedy' AS genre_name
    UNION ALL SELECT 'Bottom-Tier Character Tomozaki', 'Drama'
    UNION ALL SELECT 'Bottom-Tier Character Tomozaki', 'Romance'
    UNION ALL SELECT 'Bottom-Tier Character Tomozaki', 'School'
    UNION ALL SELECT 'Girlfriend, Girlfriend', 'Comedy'
    UNION ALL SELECT 'Girlfriend, Girlfriend', 'Romance'
    UNION ALL SELECT 'Girlfriend, Girlfriend', 'School'
    UNION ALL SELECT 'The Wrong Way to Use Healing Magic', 'Action'
    UNION ALL SELECT 'The Wrong Way to Use Healing Magic', 'Comedy'
    UNION ALL SELECT 'The Wrong Way to Use Healing Magic', 'Fantasy'
    UNION ALL SELECT 'The Wrong Way to Use Healing Magic', 'Isekai'
    UNION ALL SELECT 'The Wrong Way to Use Healing Magic', 'Magic'
    UNION ALL SELECT 'Ragna Crimson', 'Action'
    UNION ALL SELECT 'Ragna Crimson', 'Demons'
    UNION ALL SELECT 'Ragna Crimson', 'Fantasy'
    UNION ALL SELECT 'Shangri-La Frontier', 'Action'
    UNION ALL SELECT 'Shangri-La Frontier', 'Adventure'
    UNION ALL SELECT 'Shangri-La Frontier', 'Comedy'
    UNION ALL SELECT 'Shangri-La Frontier', 'Fantasy'
    UNION ALL SELECT 'Studio Apartment, Good Lighting, Angel Included', 'Comedy'
    UNION ALL SELECT 'Studio Apartment, Good Lighting, Angel Included', 'Fantasy'
    UNION ALL SELECT 'Studio Apartment, Good Lighting, Angel Included', 'Romance'
    UNION ALL SELECT 'Studio Apartment, Good Lighting, Angel Included', 'Slice of Life'
    UNION ALL SELECT 'Studio Apartment, Good Lighting, Angel Included', 'Supernatural'
    UNION ALL SELECT 'Chillin'' in Another World with Level 2 Super Cheat Powers', 'Adventure'
    UNION ALL SELECT 'Chillin'' in Another World with Level 2 Super Cheat Powers', 'Comedy'
    UNION ALL SELECT 'Chillin'' in Another World with Level 2 Super Cheat Powers', 'Fantasy'
    UNION ALL SELECT 'Chillin'' in Another World with Level 2 Super Cheat Powers', 'Isekai'
    UNION ALL SELECT 'Chillin'' in Another World with Level 2 Super Cheat Powers', 'Slice of Life'
    UNION ALL SELECT 'I Was Reincarnated as the 7th Prince So I Can Take My Time Perfecting My Magical Ability', 'Action'
    UNION ALL SELECT 'I Was Reincarnated as the 7th Prince So I Can Take My Time Perfecting My Magical Ability', 'Adventure'
    UNION ALL SELECT 'I Was Reincarnated as the 7th Prince So I Can Take My Time Perfecting My Magical Ability', 'Fantasy'
    UNION ALL SELECT 'I Was Reincarnated as the 7th Prince So I Can Take My Time Perfecting My Magical Ability', 'Isekai'
    UNION ALL SELECT 'I Was Reincarnated as the 7th Prince So I Can Take My Time Perfecting My Magical Ability', 'Magic'
    UNION ALL SELECT 'The Demon Sword Master of Excalibur Academy', 'Action'
    UNION ALL SELECT 'The Demon Sword Master of Excalibur Academy', 'Demons'
    UNION ALL SELECT 'The Demon Sword Master of Excalibur Academy', 'Fantasy'
    UNION ALL SELECT 'The Demon Sword Master of Excalibur Academy', 'School'
    UNION ALL SELECT 'Parallel World Pharmacy', 'Adventure'
    UNION ALL SELECT 'Parallel World Pharmacy', 'Fantasy'
    UNION ALL SELECT 'Parallel World Pharmacy', 'Isekai'
    UNION ALL SELECT 'Parallel World Pharmacy', 'Slice of Life'
) AS t
JOIN Anime a ON a.title = t.title COLLATE utf8mb4_0900_ai_ci
JOIN Genre g ON g.genre_name = t.genre_name COLLATE utf8mb4_0900_ai_ci;

INSERT INTO Voice_Actor (name, language, agency, image_url)
VALUES
('Gen Sato', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n141083-Oc5rYAP6e3D7.jpg'),
('Hisako Kanemoto', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n103555-2ZtBwZfy9DTi.jpg'),
('Ayaka Nanase', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n119626-dYC5gag3c25s.png'),
('Kengo Takanashi', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n110477-Hhj6Gt7Vqy57.jpg'),
('Atsuko Tanaka', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n95100-v07xvA8V2Yeh.png'),
('Shuichiro Umeda', 'Japanese', 'Agency not listed', NULL),
('Hikaru Tohno', 'Japanese', 'Agency not listed', NULL),
('Hana Tamegai', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n145692-nUczeMHtNnMm.png'),
('Aya Yamane', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n152204-KPn660ma9Qyv.jpg'),
('Mari Hino', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n119707-gZ4Zew3Pdulp.png'),
('Makoto Koichi', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n129325-RhR0e5aA6Yj5.png'),
('Eriko Matsui', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n115835-3uhE3pEKEsEN.png'),
('Hiromi Igarashi', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n104876-CF5LzglyzCXx.jpg'),
('Aya Suzaki', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n114834-WWHMBVvu2Lzu.png'),
('Maria Naganawa', 'Japanese', 'Agency not listed', 'https://s4.anilist.co/file/anilistcdn/staff/large/n118923-bYbaw5gwD25l.png');

INSERT INTO `Character` (name, role_type, image_url, anime_id)
SELECT t.character_name, t.role_type, t.image_url, a.anime_id
FROM (
    SELECT 'Fumiya Tomozaki' AS character_name, 'Protagonist' AS role_type, 'https://s4.anilist.co/file/anilistcdn/character/large/b136978-aF9vqp3LdMeV.png' AS image_url, 'Bottom-Tier Character Tomozaki' AS anime_title
    UNION ALL SELECT 'Aoi Hinami', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b136977-xjr9aml0CrIb.png', 'Bottom-Tier Character Tomozaki'
    UNION ALL SELECT 'Manami Nanami', 'Main', NULL, 'Bottom-Tier Character Tomozaki'
    UNION ALL SELECT 'Fuka Kikuchi', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b136979-KZW38ANA8Xsc.png', 'Bottom-Tier Character Tomozaki'
    UNION ALL SELECT 'Naoya Mukai', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b162887-d4IfJSmpGnxr.jpg', 'Girlfriend, Girlfriend'
    UNION ALL SELECT 'Saki Saki', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b162886-jHVw29KuITzO.png', 'Girlfriend, Girlfriend'
    UNION ALL SELECT 'Nagisa Minase', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b162885-8teW99MU3TSJ.png', 'Girlfriend, Girlfriend'
    UNION ALL SELECT 'Shino Kiryu', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b195567-1uM7mDi0pFSk.png', 'Girlfriend, Girlfriend'
    UNION ALL SELECT 'Usato Ken', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b305774-XRZfB8KQ22te.png', 'The Wrong Way to Use Healing Magic'
    UNION ALL SELECT 'Suzune Inukami', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b311041-D8ze3gkTkUGL.png', 'The Wrong Way to Use Healing Magic'
    UNION ALL SELECT 'Kazuki Ryusen', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b311040-Spi0OlKRCgMS.png', 'The Wrong Way to Use Healing Magic'
    UNION ALL SELECT 'Rose', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b313120-LYRDZTKy1hep.png', 'The Wrong Way to Use Healing Magic'
    UNION ALL SELECT 'Ragna', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b204860-aX4343KdLZBr.jpg', 'Ragna Crimson'
    UNION ALL SELECT 'Crimson', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b168967-AxC1za6w2iu2.png', 'Ragna Crimson'
    UNION ALL SELECT 'Leonica', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b269074-eQJLbwil4Efc.png', 'Ragna Crimson'
    UNION ALL SELECT 'Ultimatia', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b169000-PX8eDv6bcvGR.jpg', 'Ragna Crimson'
    UNION ALL SELECT 'Rakuro Hizutome', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b271367-RM6DwXf1D0gu.png', 'Shangri-La Frontier'
    UNION ALL SELECT 'Towa Amane', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b281520-2l1wxzAuz9zM.png', 'Shangri-La Frontier'
    UNION ALL SELECT 'Rei Saiga', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b281519-reQ83dGVLifA.png', 'Shangri-La Frontier'
    UNION ALL SELECT 'Emul', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b281522-AuvXcHPoq0tX.jpg', 'Shangri-La Frontier'
    UNION ALL SELECT 'Shintaro Tokumitsu', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b316296-LEdO3kHUVxzW.png', 'Studio Apartment, Good Lighting, Angel Included'
    UNION ALL SELECT 'Towa', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b316297-e7tiChyA8dSb.png', 'Studio Apartment, Good Lighting, Angel Included'
    UNION ALL SELECT 'Tsumugi Tsutsumi', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b320697-38s4RXskbQMM.png', 'Studio Apartment, Good Lighting, Angel Included'
    UNION ALL SELECT 'Noel Izumi', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b320698-KEeSD1m5iUYZ.png', 'Studio Apartment, Good Lighting, Angel Included'
    UNION ALL SELECT 'Flio', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b207817-qASI8yFeofFc.png', 'Chillin'' in Another World with Level 2 Super Cheat Powers'
    UNION ALL SELECT 'Fenrys', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b207783-xTQPxVkbufxk.png', 'Chillin'' in Another World with Level 2 Super Cheat Powers'
    UNION ALL SELECT 'Balirossa', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b330481-txIsS86QAMd1.png', 'Chillin'' in Another World with Level 2 Super Cheat Powers'
    UNION ALL SELECT 'Blossom', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b330482-CzOEkmAZ5B01.png', 'Chillin'' in Another World with Level 2 Super Cheat Powers'
    UNION ALL SELECT 'Lloyd', 'Protagonist', 'https://s4.anilist.co/file/anilistcdn/character/large/b290877-6HWUMoNASz0w.png', 'I Was Reincarnated as the 7th Prince So I Can Take My Time Perfecting My Magical Ability'
    UNION ALL SELECT 'Lloyd (Previous Life)', 'Main', NULL, 'I Was Reincarnated as the 7th Prince So I Can Take My Time Perfecting My Magical Ability'
    UNION ALL SELECT 'Albert', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b329067-eyGBidNkUOii.jpg', 'I Was Reincarnated as the 7th Prince So I Can Take My Time Perfecting My Magical Ability'
    UNION ALL SELECT 'Shiro', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b329069-vIiIhq16CeWc.jpg', 'I Was Reincarnated as the 7th Prince So I Can Take My Time Perfecting My Magical Ability'
    UNION ALL SELECT 'Leonis Death Magnus', 'Protagonist', 'https://shikimori.one/system/characters/original/202827.jpg?1711406091', 'The Demon Sword Master of Excalibur Academy'
    UNION ALL SELECT 'Riselia Ray Crystalia', 'Main', 'https://shikimori.one/system/characters/original/202403.jpg?1712075381', 'The Demon Sword Master of Excalibur Academy'
    UNION ALL SELECT 'Elphine Fillet', 'Main', NULL, 'The Demon Sword Master of Excalibur Academy'
    UNION ALL SELECT 'Regina Mercedes', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b228793-1tp1EuudNKNc.png', 'The Demon Sword Master of Excalibur Academy'
    UNION ALL SELECT 'Falma de Medicis', 'Protagonist', 'https://shikimori.one/system/characters/original/180198.jpg?1706570204', 'Parallel World Pharmacy'
    UNION ALL SELECT 'Eleonore Bonnefoi', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b269675-7bUJS7KKE7zR.jpg', 'Parallel World Pharmacy'
    UNION ALL SELECT 'Charlotte Soller', 'Main', 'https://s4.anilist.co/file/anilistcdn/character/large/b269676-3iwzFzEhtXGQ.jpg', 'Parallel World Pharmacy'
    UNION ALL SELECT 'Blanche de Medicis', 'Supporting', 'https://s4.anilist.co/file/anilistcdn/character/large/b278209-yV20p1V8BG3t.png', 'Parallel World Pharmacy'
) AS t
JOIN Anime a ON a.title = t.anime_title COLLATE utf8mb4_0900_ai_ci;

INSERT INTO Voice (voice_actor_id, character_id, role_priority)
SELECT va.voice_actor_id, c.character_id, t.role_priority
FROM (
    SELECT 'Gen Sato' AS actor_name, 'Fumiya Tomozaki' AS character_name, 'Bottom-Tier Character Tomozaki' AS anime_title, 'Main' AS role_priority
    UNION ALL SELECT 'Hisako Kanemoto', 'Aoi Hinami', 'Bottom-Tier Character Tomozaki', 'Main'
    UNION ALL SELECT 'Ikumi Hasegawa', 'Manami Nanami', 'Bottom-Tier Character Tomozaki', 'Main'
    UNION ALL SELECT 'Ai Kayano', 'Fuka Kikuchi', 'Bottom-Tier Character Tomozaki', 'Supporting'
    UNION ALL SELECT 'Junya Enoki', 'Naoya Mukai', 'Girlfriend, Girlfriend', 'Main'
    UNION ALL SELECT 'Ayane Sakura', 'Saki Saki', 'Girlfriend, Girlfriend', 'Main'
    UNION ALL SELECT 'Azumi Waki', 'Nagisa Minase', 'Girlfriend, Girlfriend', 'Main'
    UNION ALL SELECT 'Rie Takahashi', 'Shino Kiryu', 'Girlfriend, Girlfriend', 'Supporting'
    UNION ALL SELECT 'Shogo Sakata', 'Usato Ken', 'The Wrong Way to Use Healing Magic', 'Main'
    UNION ALL SELECT 'Ayaka Nanase', 'Suzune Inukami', 'The Wrong Way to Use Healing Magic', 'Main'
    UNION ALL SELECT 'Kengo Takanashi', 'Kazuki Ryusen', 'The Wrong Way to Use Healing Magic', 'Main'
    UNION ALL SELECT 'Atsuko Tanaka', 'Rose', 'The Wrong Way to Use Healing Magic', 'Supporting'
    UNION ALL SELECT 'Chiaki Kobayashi', 'Ragna', 'Ragna Crimson', 'Main'
    UNION ALL SELECT 'Ayumu Murase', 'Crimson', 'Ragna Crimson', 'Main'
    UNION ALL SELECT 'Inori Minase', 'Leonica', 'Ragna Crimson', 'Main'
    UNION ALL SELECT 'Reina Ueda', 'Ultimatia', 'Ragna Crimson', 'Supporting'
    UNION ALL SELECT 'Yuma Uchida', 'Rakuro Hizutome', 'Shangri-La Frontier', 'Main'
    UNION ALL SELECT 'Yoko Hikasa', 'Towa Amane', 'Shangri-La Frontier', 'Main'
    UNION ALL SELECT 'Azumi Waki', 'Rei Saiga', 'Shangri-La Frontier', 'Main'
    UNION ALL SELECT 'Rina Hidaka', 'Emul', 'Shangri-La Frontier', 'Supporting'
    UNION ALL SELECT 'Shuichiro Umeda', 'Shintaro Tokumitsu', 'Studio Apartment, Good Lighting, Angel Included', 'Main'
    UNION ALL SELECT 'Hikaru Tohno', 'Towa', 'Studio Apartment, Good Lighting, Angel Included', 'Main'
    UNION ALL SELECT 'Hana Tamegai', 'Tsumugi Tsutsumi', 'Studio Apartment, Good Lighting, Angel Included', 'Supporting'
    UNION ALL SELECT 'Saori Onishi', 'Noel Izumi', 'Studio Apartment, Good Lighting, Angel Included', 'Supporting'
    UNION ALL SELECT 'Satoshi Hino', 'Flio', 'Chillin'' in Another World with Level 2 Super Cheat Powers', 'Main'
    UNION ALL SELECT 'Rie Kugimiya', 'Fenrys', 'Chillin'' in Another World with Level 2 Super Cheat Powers', 'Main'
    UNION ALL SELECT 'Aya Yamane', 'Balirossa', 'Chillin'' in Another World with Level 2 Super Cheat Powers', 'Main'
    UNION ALL SELECT 'Mari Hino', 'Blossom', 'Chillin'' in Another World with Level 2 Super Cheat Powers', 'Supporting'
    UNION ALL SELECT 'Makoto Koichi', 'Lloyd', 'I Was Reincarnated as the 7th Prince So I Can Take My Time Perfecting My Magical Ability', 'Main'
    UNION ALL SELECT 'Jun Fukuyama', 'Lloyd (Previous Life)', 'I Was Reincarnated as the 7th Prince So I Can Take My Time Perfecting My Magical Ability', 'Main'
    UNION ALL SELECT 'Shun Horie', 'Albert', 'I Was Reincarnated as the 7th Prince So I Can Take My Time Perfecting My Magical Ability', 'Supporting'
    UNION ALL SELECT 'Eriko Matsui', 'Shiro', 'I Was Reincarnated as the 7th Prince So I Can Take My Time Perfecting My Magical Ability', 'Supporting'
    UNION ALL SELECT 'Marina Inoue', 'Leonis Death Magnus', 'The Demon Sword Master of Excalibur Academy', 'Main'
    UNION ALL SELECT 'Yui Ishikawa', 'Riselia Ray Crystalia', 'The Demon Sword Master of Excalibur Academy', 'Main'
    UNION ALL SELECT 'Hiromi Igarashi', 'Elphine Fillet', 'The Demon Sword Master of Excalibur Academy', 'Main'
    UNION ALL SELECT 'Aya Suzaki', 'Regina Mercedes', 'The Demon Sword Master of Excalibur Academy', 'Supporting'
    UNION ALL SELECT 'Aki Toyosaki', 'Falma de Medicis', 'Parallel World Pharmacy', 'Main'
    UNION ALL SELECT 'Reina Ueda', 'Eleonore Bonnefoi', 'Parallel World Pharmacy', 'Main'
    UNION ALL SELECT 'Kaede Hondo', 'Charlotte Soller', 'Parallel World Pharmacy', 'Main'
    UNION ALL SELECT 'Maria Naganawa', 'Blanche de Medicis', 'Parallel World Pharmacy', 'Supporting'
) AS t
JOIN Voice_Actor va ON va.name = t.actor_name COLLATE utf8mb4_0900_ai_ci
JOIN Anime a        ON a.title = t.anime_title COLLATE utf8mb4_0900_ai_ci
JOIN `Character` c  ON c.name = t.character_name COLLATE utf8mb4_0900_ai_ci AND c.anime_id = a.anime_id;

INSERT INTO Staff (name, role, email, studio_id)
SELECT t.name, t.role, t.email, st.studio_id
FROM (
    SELECT 'Shinsuke Yanagi' AS name, 'Director' AS role, 's.yanagi@projectno9.example' AS email, 'Project No.9' AS studio_name
    UNION ALL SELECT 'Akane Yano', 'Character Designer', 'a.yano@projectno9.example', 'Project No.9'
    UNION ALL SELECT 'Fumihiko Shimo', 'Series Composer', 'f.shimo@projectno9.example', 'Project No.9'
    UNION ALL SELECT 'Satoshi Kuwabara', 'Director', 's.kuwabara@tezukaproductions.example', 'Tezuka Productions'
    UNION ALL SELECT 'Akiko Toyoda', 'Character Designer', 'a.toyoda@tezukaproductions.example', 'Tezuka Productions'
    UNION ALL SELECT 'Keiichiro Ochi', 'Series Composer', 'k.ochi@tezukaproductions.example', 'Tezuka Productions'
    UNION ALL SELECT 'Takahide Ogata', 'Director', 't.ogata@shineianimation.example', 'Shin-Ei Animation'
    UNION ALL SELECT 'Yoko Tanabe', 'Character Designer', 'y.tanabe@shineianimation.example', 'Shin-Ei Animation'
    UNION ALL SELECT 'Shogo Yasukawa', 'Series Composer', 's.yasukawa@shineianimation.example', 'Shin-Ei Animation'
    UNION ALL SELECT 'Ken Takahashi', 'Director', 'k.takahashi@silverlink.example', 'Silver Link'
    UNION ALL SELECT 'Shinpei Aoki', 'Character Designer', 's.aoki@silverlink.example', 'Silver Link'
    UNION ALL SELECT 'Deko Akao', 'Series Composer', 'd.akao@silverlink.example', 'Silver Link'
    UNION ALL SELECT 'Toshiyuki Kubooka', 'Director', 't.kubooka@c2c.example', 'C2C'
    UNION ALL SELECT 'Ayumi Kurashima', 'Character Designer', 'a.kurashima@c2c.example', 'C2C'
    UNION ALL SELECT 'Kazuyuki Fudeyasu', 'Series Composer', 'k.fudeyasu@c2c.example', 'C2C'
    UNION ALL SELECT 'Kenta Onishi', 'Director', 'k.onishi@okurutonoboru.example', 'Okuruto Noboru'
    UNION ALL SELECT 'Yuya Uetake', 'Character Designer', 'y.uetake@okurutonoboru.example', 'Okuruto Noboru'
    UNION ALL SELECT 'Shogo Yasukawa', 'Series Composer', 's.yasukawa@okurutonoboru.example', 'Okuruto Noboru'
    UNION ALL SELECT 'Yoshiaki Iwasaki', 'Director', 'y.iwasaki@jcstaff.example', 'J.C.Staff'
    UNION ALL SELECT 'Sota Suwa', 'Character Designer', 's.suwa@jcstaff.example', 'J.C.Staff'
    UNION ALL SELECT 'Megumi Shimizu', 'Series Composer', 'm.shimizu@jcstaff.example', 'J.C.Staff'
    UNION ALL SELECT 'Jin Tamamura', 'Director', 'j.tamamura@tsumugiakitaanimelab.example', 'Tsumugi Akita Anime Lab'
    UNION ALL SELECT 'Naru Nishikori', 'Character Designer', 'n.nishikori@tsumugiakitaanimelab.example', 'Tsumugi Akita Anime Lab'
    UNION ALL SELECT 'Yuichi Abe', 'Action Director', 'y.abe@tsumugiakitaanimelab.example', 'Tsumugi Akita Anime Lab'
    UNION ALL SELECT 'Hiroyuki Morita', 'Director', 'h.morita@passione.example', 'Passione'
    UNION ALL SELECT 'Takayuki Noguchi', 'Character Designer', 't.noguchi@passione.example', 'Passione'
    UNION ALL SELECT 'Kunihiko Okada', 'Series Composer', 'k.okada@passione.example', 'Passione'
    UNION ALL SELECT 'Keizo Kusakawa', 'Director', 'k.kusakawa@diomedea.example', 'Diomedea'
    UNION ALL SELECT 'Mayuko Matsumoto', 'Character Designer', 'm.matsumoto@diomedea.example', 'Diomedea'
    UNION ALL SELECT 'Wataru Watari', 'Series Composer', 'w.watari@diomedea.example', 'Diomedea'
) AS t
JOIN Studio st ON st.name = t.studio_name COLLATE utf8mb4_0900_ai_ci;


-- ============================================================
-- 11. SAMPLE STAFF, CONTRACTS, REVIEWS AND BOOKMARKS
--     All people below are FICTIONAL sample data (e-mails use the reserved
--     .example domain). Staff belong to a studio; Hire = a voice actor under
--     contract with a studio (an expired contract shows as "Expired").
-- ============================================================

INSERT INTO Staff (name, role, email, studio_id)
SELECT t.name, t.role, t.email, st.studio_id
FROM (
    SELECT 'Kenji Aoyama' AS name, 'Director' AS role, 'k.aoyama@witstudio.example' AS email, 'Wit Studio' AS studio_name
    UNION ALL SELECT 'Mio Takeda', 'Producer', 'm.takeda@witstudio.example', 'Wit Studio'
    UNION ALL SELECT 'Sora Hayashi', 'Animation Director', 's.hayashi@witstudio.example', 'Wit Studio'
    UNION ALL SELECT 'Ryo Kitagawa', 'Director', 'r.kitagawa@studiobones.example', 'Studio Bones'
    UNION ALL SELECT 'Emi Sakurai', 'Producer', 'e.sakurai@studiobones.example', 'Studio Bones'
    UNION ALL SELECT 'Taiga Nomura', 'Art Director', 't.nomura@studiobones.example', 'Studio Bones'
    UNION ALL SELECT 'Hinata Kuroda', 'Director', 'h.kuroda@ufotable.example', 'ufotable'
    UNION ALL SELECT 'Yuto Ishizaki', 'Producer', 'y.ishizaki@ufotable.example', 'ufotable'
    UNION ALL SELECT 'Nanami Fujii', 'Animation Director', 'n.fujii@ufotable.example', 'ufotable'
    UNION ALL SELECT 'Akira Tsukino', 'Director', 'a.tsukino@studioghibli.example', 'Studio Ghibli'
    UNION ALL SELECT 'Chiyo Maeda', 'Producer', 'c.maeda@studioghibli.example', 'Studio Ghibli'
    UNION ALL SELECT 'Shun Ogawa', 'Art Director', 's.ogawa@studioghibli.example', 'Studio Ghibli'
    UNION ALL SELECT 'Reina Kamiya', 'Director', 'r.kamiya@madhouse.example', 'Madhouse'
    UNION ALL SELECT 'Daiki Mizuno', 'Producer', 'd.mizuno@madhouse.example', 'Madhouse'
    UNION ALL SELECT 'Aya Hoshino', 'Sound Director', 'a.hoshino@madhouse.example', 'Madhouse'
    UNION ALL SELECT 'Haruto Sugimoto', 'Director', 'h.sugimoto@mappa.example', 'MAPPA'
    UNION ALL SELECT 'Kaede Ueno', 'Producer', 'k.ueno@mappa.example', 'MAPPA'
    UNION ALL SELECT 'Ren Matsuda', 'Animation Director', 'r.matsuda@mappa.example', 'MAPPA'
    UNION ALL SELECT 'Miyu Arai', 'Director', 'm.arai@kyotoanimation.example', 'Kyoto Animation'
    UNION ALL SELECT 'Sota Kimura', 'Producer', 's.kimura@kyotoanimation.example', 'Kyoto Animation'
    UNION ALL SELECT 'Tsubasa Endo', 'Art Director', 't.endo@kyotoanimation.example', 'Kyoto Animation'
    UNION ALL SELECT 'Itsuki Nakagawa', 'Director', 'i.nakagawa@whitefox.example', 'White Fox'
    UNION ALL SELECT 'Rin Shimizu', 'Producer', 'r.shimizu@whitefox.example', 'White Fox'
    UNION ALL SELECT 'Kota Yamashita', 'Sound Director', 'k.yamashita@whitefox.example', 'White Fox'
) AS t
JOIN Studio st ON st.name = t.studio_name COLLATE utf8mb4_0900_ai_ci;

INSERT INTO Voice_Actor (name, language, agency, image_url)
VALUES
('Hana Minami', 'Japanese', 'Sample Agency', NULL),
('Kaito Fujisawa', 'Japanese', 'Sample Agency', NULL),
('Rina Takagi', 'Japanese', 'Sample Agency', NULL),
('Souta Hirano', 'Japanese', 'Sample Agency', NULL),
('Yuna Kato', 'Japanese', 'Sample Agency', NULL),
('Daiki Morita', 'Japanese', 'Sample Agency', NULL),
('Nao Ibuki', 'Japanese', 'Sample Agency', NULL),
('Ayumu Sena', 'Japanese', 'Sample Agency', NULL);

INSERT INTO Hire (studio_id, voice_actor_id, hire_date, contract_expire_date, salary)
SELECT st.studio_id, va.voice_actor_id, t.hire_date, t.contract_expire_date, NULL
FROM (
    SELECT 'Madhouse' AS studio_name, 'Hana Minami' AS actor_name, DATE('2022-04-01') AS hire_date, DATE('2027-03-31') AS contract_expire_date
    UNION ALL SELECT 'Madhouse', 'Kaito Fujisawa', DATE('2019-04-01'), DATE('2023-03-31')
    UNION ALL SELECT 'Studio Bones', 'Hana Minami', DATE('2023-04-01'), DATE('2026-12-31')
    UNION ALL SELECT 'MAPPA', 'Rina Takagi', DATE('2023-04-01'), DATE('2028-03-31')
    UNION ALL SELECT 'MAPPA', 'Souta Hirano', DATE('2021-04-01'), DATE('2026-03-31')
    UNION ALL SELECT 'White Fox', 'Souta Hirano', DATE('2022-10-01'), DATE('2027-09-30')
    UNION ALL SELECT 'Wit Studio', 'Yuna Kato', DATE('2024-01-01'), DATE('2027-12-31')
    UNION ALL SELECT 'ufotable', 'Daiki Morita', DATE('2020-04-01'), DATE('2027-03-31')
    UNION ALL SELECT 'Kyoto Animation', 'Nao Ibuki', DATE('2018-04-01'), DATE('2025-03-31')
    UNION ALL SELECT 'Kyoto Animation', 'Ayumu Sena', DATE('2025-04-01'), DATE('2028-03-31')
) AS t
JOIN Studio st      ON st.name = t.studio_name COLLATE utf8mb4_0900_ai_ci
JOIN Voice_Actor va ON va.name = t.actor_name COLLATE utf8mb4_0900_ai_ci;

INSERT INTO Review (viewer_id, anime_id, rating_score, review_text)
SELECT ac.account_id, a.anime_id, t.rating_score, t.review_text
FROM (
    SELECT 'john_doe' AS username, 'Steins;Gate' AS anime_title, 9 AS rating_score, 'A tense time-travel story that keeps getting better with every episode.' AS review_text
    UNION ALL SELECT 'john_doe', 'Death Note', 8, 'Great cat-and-mouse thriller, a little slow near the end.'
    UNION ALL SELECT 'mika_sato', 'Steins;Gate', 10, 'My all-time favourite. The last episodes are perfect.'
    UNION ALL SELECT 'mika_sato', 'Death Note', 9, 'Clever, tense and very quotable.'
    UNION ALL SELECT 'mika_sato', 'Spirited Away', 10, 'Beautiful from the first minute to the last.'
) AS t
JOIN Account ac ON ac.username = t.username COLLATE utf8mb4_0900_ai_ci
JOIN Anime a    ON a.title = t.anime_title COLLATE utf8mb4_0900_ai_ci;

INSERT INTO Bookmark (viewer_id, anime_id, watch_status)
SELECT ac.account_id, a.anime_id, t.watch_status
FROM (
    SELECT 'john_doe' AS username, 'Steins;Gate' AS anime_title, 'Completed' AS watch_status
    UNION ALL SELECT 'john_doe', 'Death Note', 'Watching'
    UNION ALL SELECT 'john_doe', 'Hunter x Hunter', 'Plan to watch'
    UNION ALL SELECT 'mika_sato', 'Spirited Away', 'Completed'
) AS t
JOIN Account ac ON ac.username = t.username COLLATE utf8mb4_0900_ai_ci
JOIN Anime a    ON a.title = t.anime_title COLLATE utf8mb4_0900_ai_ci;