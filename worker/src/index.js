// Riff Teller – API Worker
//
//   GET /stories?q=&page=&decade=&genre=&sort=&format=   catalogo Famous Song
//        decade = 1970, genre = primo tag, sort = recent | year | title,
//        format = racconto | intervista (senza: tutti)
//   GET /facets                         decenni e generi disponibili (per i filtri)
//   GET /artists                        artisti con almeno un racconto
//   GET /artists/:id                    carta d'identità, eventi, racconti
//   GET /timeline?artists=a,b           linea del tempo (eventi solo con artisti scelti, max 2)
//   GET /stories/:id                    testo, timing, link, metadati
//   GET /stream/:id                     playlist HLS con URL firmati (5 min)
//   GET /key/:id?exp&sig                chiave AES-128 (URL firmato, legato all'IP)
//   GET /seg/:id/:name?exp&sig          segmento HLS da Workers KV (URL firmato)
//
// Token app (header X-App-Token) obbligatorio su /stories, /facets, /artists, /timeline e /stream.
// /key e /seg vengono richiesti direttamente dal player, che non può
// aggiungere header su iOS e sul web: il token viene verificato quando /stream
// emette gli URL firmati, che scadono dopo SIGNED_URL_TTL secondi. L'URL della
// chiave è anche legato all'IP del client.
import { rewritePlaylist } from './lib/playlist.js';
import { FORMATS, getArtist, getFacets, getKeyRow, getMedia, getStory, getTimeline, listArtists, listStories } from './lib/queries.js';
import { allowedOrigin, appTokenOk, corsHeaders, safeEqual, sign, unwrapKey, verifySigned } from './lib/security.js';

const ID = /^[a-z0-9-]{3,100}$/;
const SEG = /^seg_\d{3,}\.ts$/;
const SORTS = new Set(['recent', 'year', 'title']);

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

      if (route === 'facets' && parts.length === 1) {
        return respond(await getFacets(env.DB), 200, cors);
      }

      if (route === 'artists' && parts.length === 1) {
        return respond({ items: await listArtists(env.DB) }, 200, cors);
      }

      if (route === 'artists' && parts.length === 2) {
        if (!ID.test(id)) return error(404, 'non trovato', cors);
        const artist = await getArtist(env.DB, id);
        return artist ? respond(artist, 200, cors) : error(404, 'non trovato', cors);
      }

      if (route === 'timeline' && parts.length === 1) {
        const ids = (url.searchParams.get('artists') || '').split(',').map((s) => s.trim()).filter(Boolean);
        if (ids.length > 2 || ids.some((a) => !ID.test(a))) return error(400, 'artists: al massimo 2 id validi', cors);
        return respond(await getTimeline(env.DB, [...new Set(ids)]), 200, cors);
      }

      if (route === 'stories' && parts.length === 1) {
        const p = url.searchParams;
        const page = Math.max(1, Math.min(500, parseInt(p.get('page') || '1', 10) || 1));
        const q = (p.get('q') || '').slice(0, 100);
        let decade;
        if (p.get('decade')) {
          decade = Number(p.get('decade'));
          if (!Number.isInteger(decade) || decade % 10 !== 0 || decade < 1900 || decade > 2100) {
            return error(400, 'decade deve essere un decennio, es. 1970', cors);
          }
        }
        const genre = (p.get('genre') || '').trim().slice(0, 40) || undefined;
        const sort = p.get('sort') || 'recent';
        if (!SORTS.has(sort)) return error(400, 'sort deve essere recent, year o title', cors);
        const format = p.get('format') || undefined;
        if (format && !FORMATS.has(format)) return error(400, 'format deve essere racconto o intervista', cors);
        return respond(await listStories(env.DB, { q, page, decade, genre, sort, format }), 200, cors);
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
