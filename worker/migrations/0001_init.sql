-- Riff Teller – schema iniziale D1

CREATE TABLE stories (
  id            TEXT PRIMARY KEY,
  type          TEXT NOT NULL CHECK (type IN ('famous_song', 'accadde_oggi')),
  date          TEXT NOT NULL,                 -- data di pubblicazione YYYY-MM-DD
  month_day     TEXT,                          -- MM-DD (Accadde oggi)
  title         TEXT NOT NULL,
  artist        TEXT,
  year          INTEGER,
  text          TEXT NOT NULL,
  timing_json   TEXT NOT NULL,
  duration_ms   INTEGER NOT NULL,
  tags          TEXT NOT NULL DEFAULT '[]',
  link_apple    TEXT,
  link_youtube  TEXT,
  link_spotify  TEXT,
  hls_prefix    TEXT NOT NULL,                 -- prefisso delle chiavi KV (stories/<id>)
  segment_count INTEGER NOT NULL,
  status        TEXT NOT NULL DEFAULT 'published' CHECK (status IN ('published', 'hidden')),
  created_at    TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE INDEX idx_stories_type_date ON stories (type, date DESC);
CREATE INDEX idx_stories_month_day ON stories (month_day);

-- Chiavi AES separate dal catalogo: le query pubbliche non le leggono mai.
CREATE TABLE story_keys (
  story_id    TEXT PRIMARY KEY REFERENCES stories (id) ON DELETE CASCADE,
  key_enc     TEXT NOT NULL,                   -- AES-128 cifrata con AES-256-GCM (KEY_ENCRYPTION_KEY), base64 cifrato+tag
  key_iv      TEXT NOT NULL,                   -- IV di GCM, base64
  hls_iv      TEXT NOT NULL,                   -- IV dei segmenti HLS, hex (0x...)
  kek_version INTEGER NOT NULL DEFAULT 1
);

-- Eventi di Accadde oggi, per non ripubblicarli nella stessa data.
CREATE TABLE story_events (
  story_id  TEXT NOT NULL REFERENCES stories (id) ON DELETE CASCADE,
  month_day TEXT NOT NULL,
  year      INTEGER NOT NULL,
  label     TEXT NOT NULL,
  event_key TEXT NOT NULL,
  UNIQUE (month_day, event_key)
);

CREATE INDEX idx_story_events_month_day ON story_events (month_day);

-- Ricerca testuale per /stories?q=
CREATE VIRTUAL TABLE stories_fts USING fts5 (
  title, artist, tags,
  content = 'stories',
  content_rowid = 'rowid',
  tokenize = 'unicode61 remove_diacritics 2'
);

CREATE TRIGGER stories_ai AFTER INSERT ON stories BEGIN
  INSERT INTO stories_fts (rowid, title, artist, tags) VALUES (new.rowid, new.title, new.artist, new.tags);
END;

CREATE TRIGGER stories_ad AFTER DELETE ON stories BEGIN
  INSERT INTO stories_fts (stories_fts, rowid, title, artist, tags) VALUES ('delete', old.rowid, old.title, old.artist, old.tags);
END;

CREATE TRIGGER stories_au AFTER UPDATE ON stories BEGIN
  INSERT INTO stories_fts (stories_fts, rowid, title, artist, tags) VALUES ('delete', old.rowid, old.title, old.artist, old.tags);
  INSERT INTO stories_fts (rowid, title, artist, tags) VALUES (new.rowid, new.title, new.artist, new.tags);
END;
