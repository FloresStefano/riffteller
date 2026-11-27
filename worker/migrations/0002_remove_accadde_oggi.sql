-- La sezione Accadde oggi è stata rimossa: la tabella degli eventi non serve più.
-- La colonna stories.type resta, per eventuali sezioni future.
DROP INDEX IF EXISTS idx_story_events_month_day;
DROP TABLE IF EXISTS story_events;
DROP INDEX IF EXISTS idx_stories_month_day;

-- Indici per i filtri dell'app (decennio e genere = primo tag).
CREATE INDEX IF NOT EXISTS idx_stories_year ON stories (year);
