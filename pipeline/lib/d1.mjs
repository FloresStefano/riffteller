// Accesso a D1 tramite l'API REST di Cloudflare (query parametrizzate).
const API = 'https://api.cloudflare.com/client/v4';

let cachedDbId = null;

async function cf(cfg, path, init = {}) {
  const res = await fetch(`${API}${path}`, {
    ...init,
    headers: {
      authorization: `Bearer ${cfg.cloudflare.apiToken}`,
      'content-type': 'application/json',
      ...(init.headers || {}),
    },
  });
  const body = await res.json().catch(() => ({}));
  if (!res.ok || body.success === false) {
    const msg = (body.errors || []).map((e) => `${e.code}: ${e.message}`).join('; ') || res.statusText;
    throw new Error(`Cloudflare API ${res.status} su ${path}: ${msg}`);
  }
  return body.result;
}

async function databaseId(cfg) {
  if (cachedDbId) return cachedDbId;
  const name = cfg.cloudflare.d1Name;
  const list = await cf(cfg, `/accounts/${cfg.cloudflare.accountId}/d1/database?name=${encodeURIComponent(name)}`);
  const db = (list || []).find((d) => d.name === name);
  if (!db) throw new Error(`Database D1 "${name}" non trovato. È stato creato? (vedi README)`);
  cachedDbId = db.uuid;
  return cachedDbId;
}

/** Esegue una query e restituisce le righe. */
export async function query(cfg, sql, params = []) {
  const id = await databaseId(cfg);
  const result = await cf(cfg, `/accounts/${cfg.cloudflare.accountId}/d1/database/${id}/query`, {
    method: 'POST',
    body: JSON.stringify({ sql, params }),
  });
  return result?.[0]?.results || [];
}

export async function storyExists(cfg, id) {
  const rows = await query(cfg, 'SELECT id FROM stories WHERE id = ?', [id]);
  return rows.length > 0;
}

/** Aggiorna solo le fonti di un racconto già pubblicato. */
export async function updateSources(cfg, id, sources) {
  const id2 = await query(cfg, 'SELECT id FROM stories WHERE id = ?', [id]);
  if (!id2.length) throw new Error(`Racconto ${id} non trovato in D1`);
  await query(cfg, 'UPDATE stories SET sources_json = ? WHERE id = ?', [JSON.stringify(sources), id]);
}

export async function deleteStory(cfg, id) {
  await query(cfg, 'DELETE FROM stories WHERE id = ?', [id]);
}

/** Inserisce racconto e chiave. Se il secondo passo fallisce rimuove il racconto (story_keys è in cascata). */
export async function insertStory(cfg, story, keyRow) {
  await query(
    cfg,
    `INSERT INTO stories (id, type, date, title, artist, artist_id, year, text, timing_json,
                          duration_ms, tags, link_apple, link_youtube, link_spotify,
                          hls_prefix, segment_count, sources_json, format, script_json)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    [
      story.id, story.type, story.date, story.title, story.artist ?? null, story.artist_id ?? null,
      story.year ?? null, story.text, story.timing_json, story.duration_ms, story.tags,
      story.link_apple ?? null, story.link_youtube ?? null, story.link_spotify ?? null,
      story.hls_prefix, story.segment_count, story.sources_json ?? null,
      story.format ?? 'racconto', story.script_json ?? null,
    ],
  );
  try {
    await query(
      cfg,
      'INSERT INTO story_keys (story_id, key_enc, key_iv, hls_iv, kek_version) VALUES (?, ?, ?, ?, ?)',
      [story.id, keyRow.keyEnc, keyRow.keyIv, keyRow.hlsIv, 1],
    );
  } catch (e) {
    await deleteStory(cfg, story.id).catch(() => {});
    throw e;
  }
}
