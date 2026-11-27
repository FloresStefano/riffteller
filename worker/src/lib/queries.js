// Query D1 del catalogo. Le chiavi AES stanno in story_keys e vengono lette
// solo da /key. Il genere di un racconto è il primo dei suoi tag.

export const PAGE_SIZE = 20;

const SUMMARY_COLS = `s.id, s.type, s.date, s.title, s.artist, s.year, s.duration_ms, s.tags`;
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
    date: row.date,
    title: row.title,
    artist: row.artist,
    year: row.year,
    genre: tags[0] ?? null,
    durationMs: row.duration_ms,
    tags,
  };
}

export async function listStories(db, { q, page = 1, decade, genre, sort = 'recent' }) {
  const where = [PUBLISHED];
  const params = [];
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

export async function getStory(db, id) {
  const row = await db
    .prepare(
      `SELECT ${SUMMARY_COLS}, s.text, s.timing_json, s.link_apple, s.link_youtube, s.link_spotify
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
