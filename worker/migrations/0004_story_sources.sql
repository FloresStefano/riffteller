-- Fonti del racconto: JSON [{ "title": "…", "url": "https://…" }].
-- Mostrate sotto il testo nell'app, mai lette dalla voce.
ALTER TABLE stories ADD COLUMN sources_json TEXT;
