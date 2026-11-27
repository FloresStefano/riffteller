// Query D1 del catalogo. Le chiavi AES stanno in story_keys e vengono lette
// solo da /key.

export const PAGE_SIZE = 20;

const SUMMARY_COLS = `s.id, s.type, s.date, s.month_day, s.title, s.artist, s.year, s.duration_ms, s.tags`;

export function todayRome(now = new Date()) {
  return new Intl.DateTimeFormat('sv-SE', { timeZone: 'Europe/Rome' }).format(now);
}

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
  return {
    id: row.id,
    type: row.type,
    date: row.date,
    monthDay: row.month_day,
    title: row.title,
    artist: row.artist,
    year: row.year,
    durationMs: row.duration_ms,
    tags: JSON.parse(row.tags || '[]'),
  };
}

export async function listStories(db, { type, q, page = 1, month }) {
  const where = [`s.status = 'published'`];
  const params = [];
  let from = 'stories s';
  if (type) {
    where.push('s.type = ?');
    params.push(type);
  }
  if (month) {
    where.push(`substr(s.date, 1, 7) = ?`);
    params.push(month);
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
       ORDER BY s.date DESC, s.created_at DESC LIMIT ? OFFSET ?`,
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

export async function getToday(db, now = new Date()) {
  const date = todayRome(now);
  const row = await db
    .prepare(
      `SELECT ${SUMMARY_COLS} FROM stories s
        WHERE s.type = 'accadde_oggi' AND s.status = 'published' AND s.date <= ?
        ORDER BY s.date DESC LIMIT 1`,
    )
    .bind(date)
    .first();
  return { date, isToday: row?.date === date, episode: row ? summary(row) : null };
}

export async function getStory(db, id) {
  const row = await db
    .prepare(
      `SELECT ${SUMMARY_COLS}, s.text, s.timing_json, s.link_apple, s.link_youtube, s.link_spotify
         FROM stories s WHERE s.id = ? AND s.status = 'published'`,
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
  return db
    .prepare(`SELECT s.hls_prefix FROM stories s WHERE s.id = ? AND s.status = 'published'`)
    .bind(id)
    .first();
}

export async function getKeyRow(db, id) {
  return db
    .prepare(
      `SELECT k.key_enc, k.key_iv FROM story_keys k JOIN stories s ON s.id = k.story_id
        WHERE k.story_id = ? AND s.status = 'published'`,
    )
    .bind(id)
    .first();
}
