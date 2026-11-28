// Query D1 del catalogo. Le chiavi AES stanno in story_keys e vengono lette
// solo da /key. Il genere di un racconto è il primo dei suoi tag.

export const PAGE_SIZE = 20;

const SUMMARY_COLS = `s.id, s.type, s.format, s.date, s.title, s.artist, s.artist_id, s.year, s.duration_ms, s.tags`;
export const FORMATS = new Set(['racconto', 'intervista']);
const PUBLISHED = `s.status = 'published' AND s.type = 'famous_song'`;
const GENRE = `lower(json_extract(s.tags, '$[0]'))`;

const SORTS = {
  recent: 's.date DESC, s.created_at DESC',
  year: 's.year ASC, s.title ASC',
  title: 's.title COLLATE NOCASE ASC',
};

/** Trasforma il testo di ricerca in una query FTS5 sicura: parole tra virgolette con prefisso. */
export function ftsQuery(q) {
  const words = (q || '')
    .normalize('NFKC')
    .split(/[^\p{L}\p{N}]+/u)
    .filter((w) => w.length > 0)
    .slice(0, 8);
  return words.length ? words.map((w) => `"${w}"*`).join(' ') : null;
}

export function summary(row) {
  const tags = JSON.parse(row.tags || '[]');
  return {
    id: row.id,
    type: row.type,
    format: row.format ?? 'racconto',
    date: row.date,
    title: row.title,
    artist: row.artist,
    artistId: row.artist_id,
    year: row.year,
    genre: tags[0] ?? null,
    durationMs: row.duration_ms,
    tags,
  };
}

export async function listStories(db, { q, page = 1, decade, genre, sort = 'recent', format }) {
  const where = [PUBLISHED];
  const params = [];
  if (FORMATS.has(format)) {
    where.push('s.format = ?');
    params.push(format);
  }
  let from = 'stories s';
  if (Number.isInteger(decade)) {
    where.push('s.year >= ? AND s.year < ?');
    params.push(decade, decade + 10);
  }
  if (genre) {
    where.push(`${GENRE} = ?`);
    params.push(genre.toLowerCase());
  }
  const fts = ftsQuery(q);
  if (fts) {
    from = 'stories_fts f JOIN stories s ON s.rowid = f.rowid';
    where.push('stories_fts MATCH ?');
    params.push(fts);
  }
  const offset = (page - 1) * PAGE_SIZE;
  const { results } = await db
    .prepare(
      `SELECT ${SUMMARY_COLS} FROM ${from} WHERE ${where.join(' AND ')}
       ORDER BY ${SORTS[sort] || SORTS.recent} LIMIT ? OFFSET ?`,
    )
    .bind(...params, PAGE_SIZE + 1, offset)
    .all();
  return {
    page,
    pageSize: PAGE_SIZE,
    hasMore: results.length > PAGE_SIZE,
    items: results.slice(0, PAGE_SIZE).map(summary),
  };
}

/** Valori disponibili per i filtri: decenni e generi con il numero di racconti. */
export async function getFacets(db) {
  const [decades, genres, total] = await db.batch([
    db.prepare(
      `SELECT (s.year / 10) * 10 AS decade, count(*) AS count FROM stories s
        WHERE ${PUBLISHED} AND s.year IS NOT NULL GROUP BY decade ORDER BY decade`,
    ),
    db.prepare(
      `SELECT ${GENRE} AS genre, count(*) AS count FROM stories s
        WHERE ${PUBLISHED} AND ${GENRE} IS NOT NULL GROUP BY genre ORDER BY count DESC, genre LIMIT 24`,
    ),
    db.prepare(`SELECT count(*) AS count FROM stories s WHERE ${PUBLISHED}`),
  ]);
  return {
    total: total.results[0]?.count ?? 0,
    decades: decades.results,
    genres: genres.results,
  };
}

/** Solo link https con titolo: il resto viene scartato. */
function parseSources(json) {
  try {
    const list = JSON.parse(json || '[]');
    return Array.isArray(list)
      ? list.filter((s) => typeof s?.title === 'string' && /^https:\/\//.test(s?.url ?? '')).map((s) => ({ title: s.title, url: s.url }))
      : [];
  } catch {
    return [];
  }
}

/** Copione di un'intervista: chi parla e dove inizia/finisce ogni battuta nel testo. */
function parseScript(json) {
  if (!json) return null;
  try {
    const s = JSON.parse(json);
    const cast = (Array.isArray(s?.cast) ? s.cast : [])
      .filter((c) => typeof c?.id === 'string' && typeof c?.name === 'string')
      .map((c) => ({ id: c.id, name: c.name, role: typeof c.role === 'string' ? c.role : null }));
    const lines = (Array.isArray(s?.lines) ? s.lines : [])
      .filter((l) => typeof l?.who === 'string' && Number.isInteger(l?.c0) && Number.isInteger(l?.c1))
      .map((l) => ({ who: l.who, c0: l.c0, c1: l.c1 }));
    return { cast, lines };
  } catch {
    return null;
  }
}

export async function getStory(db, id) {
  const row = await db
    .prepare(
      `SELECT ${SUMMARY_COLS}, s.text, s.timing_json, s.link_apple, s.link_youtube, s.link_spotify, s.sources_json, s.script_json
         FROM stories s WHERE s.id = ? AND ${PUBLISHED}`,
    )
    .bind(id)
    .first();
  if (!row) return null;
  return {
    ...summary(row),
    text: row.text,
    timing: JSON.parse(row.timing_json),
    links: { apple: row.link_apple, youtube: row.link_youtube, spotify: row.link_spotify },
    sources: parseSources(row.sources_json),
    script: parseScript(row.script_json),
  };
}

export async function getMedia(db, id) {
  return db.prepare(`SELECT s.hls_prefix FROM stories s WHERE s.id = ? AND ${PUBLISHED}`).bind(id).first();
}

export async function getKeyRow(db, id) {
  return db
    .prepare(
      `SELECT k.key_enc, k.key_iv FROM story_keys k JOIN stories s ON s.id = k.story_id
        WHERE k.story_id = ? AND ${PUBLISHED}`,
    )
    .bind(id)
    .first();
}

// --- Artisti e linea del tempo --------------------------------------------

const ARTIST_STATS = `
  SELECT s.artist_id AS id, min(s.artist) AS name, count(*) AS story_count,
         min(s.year) AS first_year, max(s.year) AS last_year,
         lower(json_extract(min(s.tags), '$[0]')) AS genre
    FROM stories s
   WHERE ${PUBLISHED} AND s.artist_id IS NOT NULL`;

function artistSummary(row, card) {
  return {
    id: row.id,
    name: card?.name ?? row.name,
    storyCount: row.story_count,
    firstYear: row.first_year,
    lastYear: row.last_year,
    genre: row.genre,
    kind: card?.kind ?? null,
    origin: card?.origin ?? null,
    formedYear: card?.formed_year ?? null,
    hasCard: Boolean(card),
  };
}

/** Artisti con almeno un racconto pubblicato, in ordine alfabetico. */
export async function listArtists(db) {
  const [stats, cards] = await db.batch([
    db.prepare(`${ARTIST_STATS} GROUP BY s.artist_id`),
    db.prepare(`SELECT id, name, kind, origin, formed_year FROM artists`),
  ]);
  const byId = new Map(cards.results.map((c) => [c.id, c]));
  return stats.results
    .map((r) => artistSummary(r, byId.get(r.id)))
    .sort((a, b) => a.name.localeCompare(b.name, 'it', { sensitivity: 'base' }));
}

/** Carta d'identità, eventi e racconti di un artista (null se non ha racconti). */
export async function getArtist(db, id) {
  const [stats, card, events, stories] = await db.batch([
    db.prepare(`${ARTIST_STATS} AND s.artist_id = ? GROUP BY s.artist_id`).bind(id),
    db.prepare(`SELECT * FROM artists WHERE id = ?`).bind(id),
    db.prepare(`SELECT year, month, day, kind, title, description FROM artist_events WHERE artist_id = ? ORDER BY year, month, day, id`).bind(id),
    db.prepare(`SELECT ${SUMMARY_COLS} FROM stories s WHERE ${PUBLISHED} AND s.artist_id = ? ORDER BY s.year, s.title`).bind(id),
  ]);
  const row = stats.results[0];
  if (!row) return null;
  const c = card.results[0];
  return {
    ...artistSummary(row, c),
    endedYear: c?.ended_year ?? null,
    genres: c ? JSON.parse(c.genres || '[]') : row.genre ? [row.genre] : [],
    summary: c?.summary ?? null,
    members: c ? JSON.parse(c.members || '[]') : [],
    events: events.results,
    stories: stories.results.map(summary),
  };
}

/**
 * Linea del tempo. Senza artisti: solo i racconti. Con 1-2 artisti: i loro
 * racconti e i loro eventi. Restituisce anche il conteggio per decennio.
 */
export async function getTimeline(db, artistIds = []) {
  const filter = artistIds.length ? ` AND s.artist_id IN (${artistIds.map(() => '?').join(',')})` : '';
  const stmts = [
    db.prepare(`SELECT ${SUMMARY_COLS} FROM stories s WHERE ${PUBLISHED} AND s.year IS NOT NULL${filter} ORDER BY s.year, s.title`).bind(...artistIds),
  ];
  if (artistIds.length) {
    stmts.push(
      db
        .prepare(
          `SELECT e.artist_id, a.name AS artist, e.year, e.month, e.day, e.kind, e.title, e.description
             FROM artist_events e JOIN artists a ON a.id = e.artist_id
            WHERE e.artist_id IN (${artistIds.map(() => '?').join(',')})
              AND EXISTS (SELECT 1 FROM stories s WHERE s.artist_id = e.artist_id AND ${PUBLISHED})
            ORDER BY e.year, e.month, e.day, e.id`,
        )
        .bind(...artistIds),
    );
  }
  const [stories, events] = await db.batch(stmts);
  const items = [
    ...stories.results.map((r) => ({ type: 'story', year: r.year, artistId: r.artist_id, story: summary(r) })),
    ...(events?.results ?? []).map((e) => ({
      type: 'event',
      year: e.year,
      month: e.month,
      day: e.day,
      artistId: e.artist_id,
      artist: e.artist,
      kind: e.kind,
      title: e.title,
      description: e.description,
    })),
  ].sort((a, b) => a.year - b.year || (a.month ?? 13) - (b.month ?? 13) || (a.type === 'story' ? 1 : -1));
  const decades = {};
  for (const it of items) {
    const d = Math.floor(it.year / 10) * 10;
    decades[d] ??= { decade: d, stories: 0, events: 0 };
    decades[d][it.type === 'story' ? 'stories' : 'events']++;
  }
  return { artists: artistIds, decades: Object.values(decades).sort((a, b) => a.decade - b.decade), items };
}
