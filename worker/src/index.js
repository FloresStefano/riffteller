// Riff Teller – API Worker
//
//   GET /today                          episodio di Accadde oggi del giorno (o l'ultimo)
//   GET /stories?type=&q=&page=&month=  catalogo (month = YYYY-MM, per il calendario)
//   GET /stories/:id                    testo, timing, link, metadati
//   GET /stream/:id                     playlist HLS con URL firmati (5 min)
//   GET /key/:id?exp&sig                chiave AES-128 (URL firmato, legato all'IP)
//   GET /seg/:id/:name?exp&sig          segmento HLS da Workers KV (URL firmato)
//
// Token app (header X-App-Token) obbligatorio su /today, /stories e /stream.
// /key e /seg vengono richiesti direttamente dal player, che non può
// aggiungere header su iOS e sul web: il token viene verificato quando /stream
// emette gli URL firmati, che scadono dopo SIGNED_URL_TTL secondi. L'URL della
// chiave è anche legato all'IP del client.
import { rewritePlaylist } from './lib/playlist.js';
import { getKeyRow, getMedia, getStory, getToday, listStories } from './lib/queries.js';
import { allowedOrigin, appTokenOk, corsHeaders, safeEqual, sign, unwrapKey, verifySigned } from './lib/security.js';
const ID = /^[a-z0-9-]{3,100}$/;
const SEG = /^seg_\d{3,}\.ts$/;
const TYPES = new Set(['famous_song', 'accadde_oggi']);

function respond(body, status, cors, extra = {}) {
  const headers = {
    'cache-control': 'no-store',
    'x-content-type-options': 'nosniff',
    'referrer-policy': 'no-referrer',
    ...cors,
    ...extra,
  };
  if (body === null || body instanceof ArrayBuffer || body instanceof Uint8Array || body instanceof ReadableStream || typeof body === 'string') {
    return new Response(body, { status, headers });
  }
  return new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json; charset=utf-8', ...headers } });
}

const error = (status, message, cors) => respond({ error: message }, status, cors);

async function limited(limiter, key) {
  if (!limiter) return false;
  const { success } = await limiter.limit({ key });
  return !success;
}

function clientIp(request) {
  return request.headers.get('cf-connecting-ip') || '127.0.0.1';
}

/** Path firmato per la chiave: include l'IP del client. */
const keySignPath = (id, ip) => `/key/${id}#${ip}`;

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const origin = allowedOrigin(request, env);
    const cors = corsHeaders(origin);
    const ttl = Number(env.SIGNED_URL_TTL || 300);
    const ip = clientIp(request);

    // Richieste da browser con Origin non ammesso: rifiutate.
    if (request.headers.get('origin') && !origin) return error(403, 'origin non ammessa', {});
    if (request.method === 'OPTIONS') return respond(null, 204, cors);
    if (request.method !== 'GET' && request.method !== 'HEAD') return error(405, 'metodo non ammesso', cors);

    const parts = url.pathname.split('/').filter(Boolean);
    const [route, id, name] = parts;

    try {
      // --- Media: URL firmati, senza token ---------------------------------
      if (route === 'seg' && parts.length === 3) {
        if (await limited(env.RL_MEDIA, ip)) return error(429, 'troppe richieste', cors);
        if (!ID.test(id) || !SEG.test(name)) return error(404, 'non trovato', cors);
        if (!(await verifySigned(env.SIGNING_SECRET, url))) return error(403, 'firma non valida o scaduta', cors);
        const media = await getMedia(env.DB, id);
        if (!media) return error(404, 'non trovato', cors);
        const seg = await env.AUDIO.get(`${media.hls_prefix}/${name}`, { type: 'stream' });
        if (!seg) return error(404, 'non trovato', cors);
        return respond(seg, 200, cors, { 'content-type': 'video/mp2t' });
      }

      if (route === 'key' && parts.length === 2) {
        if (await limited(env.RL_KEY, ip)) return error(429, 'troppe richieste', cors);
        if (!ID.test(id)) return error(404, 'non trovato', cors);
        // Un token presente ma sbagliato viene comunque rifiutato.
        if (request.headers.has('x-app-token') && !appTokenOk(request, env)) return error(401, 'token non valido', cors);
        const exp = Number(url.searchParams.get('exp'));
        const sig = url.searchParams.get('sig') || '';
        const valid =
          Number.isInteger(exp) &&
          exp >= Math.floor(Date.now() / 1000) &&
          safeEqual(sig, await sign(env.SIGNING_SECRET, keySignPath(id, ip), exp));
        if (!valid) return error(403, 'firma non valida o scaduta', cors);
        const row = await getKeyRow(env.DB, id);
        if (!row) return error(404, 'non trovato', cors);
        const key = await unwrapKey(env.KEY_ENCRYPTION_KEY, row.key_enc, row.key_iv);
        return respond(key, 200, cors, { 'content-type': 'application/octet-stream' });
      }

      // --- API con token ---------------------------------------------------
      if (await limited(env.RL_API, ip)) return error(429, 'troppe richieste', cors);
      if (!appTokenOk(request, env)) return error(401, 'token non valido', cors);

      if (route === 'today' && parts.length === 1) {
        return respond(await getToday(env.DB), 200, cors);
      }

      if (route === 'stories' && parts.length === 1) {
        const type = url.searchParams.get('type') || undefined;
        if (type && !TYPES.has(type)) return error(400, 'type non valido', cors);
        const page = Math.max(1, Math.min(500, parseInt(url.searchParams.get('page') || '1', 10) || 1));
        const month = url.searchParams.get('month') || undefined;
        if (month && !/^\d{4}-\d{2}$/.test(month)) return error(400, 'month deve essere YYYY-MM', cors);
        const q = (url.searchParams.get('q') || '').slice(0, 100);
        return respond(await listStories(env.DB, { type, q, page, month }), 200, cors);
      }

      if (route === 'stories' && parts.length === 2) {
        if (!ID.test(id)) return error(404, 'non trovato', cors);
        const story = await getStory(env.DB, id);
        return story ? respond(story, 200, cors) : error(404, 'non trovato', cors);
      }

      if (route === 'stream' && parts.length === 2) {
        if (!ID.test(id)) return error(404, 'non trovato', cors);
        const media = await getMedia(env.DB, id);
        if (!media) return error(404, 'non trovato', cors);
        const playlist = await env.AUDIO.get(`${media.hls_prefix}/index.m3u8`, { type: 'text' });
        if (!playlist) return error(404, 'non trovato', cors);
        // La chiave è firmata anche con l'IP del client.
        const exp = Math.floor(Date.now() / 1000) + ttl;
        const keySig = await sign(env.SIGNING_SECRET, keySignPath(id, ip), exp);
        const m3u8 = await rewritePlaylist(playlist, {
          origin: url.origin,
          id,
          secret: env.SIGNING_SECRET,
          ttl,
          keyUrl: `${url.origin}/key/${id}?exp=${exp}&sig=${keySig}`,
        });
        return respond(m3u8, 200, cors, { 'content-type': 'application/vnd.apple.mpegurl' });
      }

      return error(404, 'non trovato', cors);
    } catch (e) {
      console.error(e);
      return error(500, 'errore interno', cors);
    }
  },
};
