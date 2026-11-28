-- Artisti (carta d'identità) ed eventi per la linea del tempo.
-- Una scheda esiste solo per gli artisti con almeno un racconto pubblicato.

CREATE TABLE artists (
  id          TEXT PRIMARY KEY,                -- slug del nome, es. "queen"
  name        TEXT NOT NULL,
  kind        TEXT NOT NULL DEFAULT 'band' CHECK (kind IN ('band', 'solista')),
  origin      TEXT,                            -- es. "Londra, Regno Unito"
  formed_year INTEGER,
  ended_year  INTEGER,                         -- NULL se ancora in attività
  genres      TEXT NOT NULL DEFAULT '[]',      -- JSON
  summary     TEXT,                            -- 2-4 frasi
  members     TEXT NOT NULL DEFAULT '[]',      -- JSON [{name, role, from, to}]
  sources     TEXT NOT NULL DEFAULT '[]',      -- JSON [url]
  updated_at  TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE artist_events (
  id          INTEGER PRIMARY KEY AUTOINCREMENT,
  artist_id   TEXT NOT NULL REFERENCES artists (id) ON DELETE CASCADE,
  year        INTEGER NOT NULL,
  month       INTEGER,
  day         INTEGER,
  kind        TEXT NOT NULL CHECK (kind IN ('album', 'concerto', 'formazione', 'premio', 'altro')),
  title       TEXT NOT NULL,
  description TEXT,
  source      TEXT
);

CREATE INDEX idx_artist_events_artist_year ON artist_events (artist_id, year);

-- Ogni racconto punta al suo artista (slug del nome).
ALTER TABLE stories ADD COLUMN artist_id TEXT;
CREATE INDEX idx_stories_artist ON stories (artist_id);

UPDATE stories SET artist_id = 'queen' WHERE artist = 'Queen';
UPDATE stories SET artist_id = 'deep-purple' WHERE artist = 'Deep Purple';
