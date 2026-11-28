-- Due formati nello stesso catalogo: racconto (una voce) e intervista (più voci).
-- script_json, solo per le interviste: { cast: [{ id, name, role }], lines: [{ who, c0, c1 }] }
-- con c0/c1 indici nel testo mostrato (stories.text), per i nomi di chi parla.
ALTER TABLE stories ADD COLUMN format TEXT NOT NULL DEFAULT 'racconto' CHECK (format IN ('racconto', 'intervista'));
ALTER TABLE stories ADD COLUMN script_json TEXT;
CREATE INDEX idx_stories_format_date ON stories (format, date DESC);
