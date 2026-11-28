#!/usr/bin/env node
// Prova end-to-end in locale, senza toccare Cloudflare:
// D1 e Workers KV simulati da wrangler, un racconto finto con un tono di 25 s
// cifrato dalla pipeline vera, poi richieste al Worker e decodifica dello
// stream HLS con ffmpeg (che scarica chiave e segmenti dagli URL firmati).
//
//   node worker/scripts/local-e2e.mjs
import { spawn } from 'node:child_process';
import { randomBytes } from 'node:crypto';
import { mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { encodeHls } from '../../pipeline/lib/hls.mjs';
import { wrapKey } from '../../pipeline/lib/keywrap.mjs';
import { ffprobeDuration, run } from '../../pipeline/lib/proc.mjs';
import { buildTiming } from '../../pipeline/lib/timing.mjs';

const WORKER = join(fileURLToPath(import.meta.url), '..', '..');
const ROOT = join(WORKER, '..');
const TMP = join(ROOT, 'output', '_local-e2e');
const PERSIST = join(TMP, 'state');
const PORT = 8788;
const BASE = `http://127.0.0.1:${PORT}`;
const ID = 'fs-prova-locale-riff-teller';
const shell = process.platform === 'win32';

const wrangler = (args) => run('wrangler', args, { cwd: WORKER, shell });
const sqlStr = (s) => (s == null ? 'NULL' : `'${String(s).replace(/'/g, "''")}'`);

// Ogni richiesta ha un timeout, così una risposta mancante diventa un errore leggibile.
const rawFetch = globalThis.fetch;
globalThis.fetch = (u, o = {}) => {
  console.log(`  → ${o.method || 'GET'} ${String(u).slice(0, 90)}`);
  return rawFetch(u, { ...o, signal: AbortSignal.timeout(15000) });
};

let failures = 0;
function check(name, ok, detail = '') {
  console.log(`${ok ? '✓' : '✗'} ${name}${detail ? ` – ${detail}` : ''}`);
  if (!ok) failures++;
}

async function main() {
  rmSync(TMP, { recursive: true, force: true });
  mkdirSync(TMP, { recursive: true });

  const env = {
    SIGNING_SECRET: randomBytes(32).toString('base64'),
    APP_TOKEN: randomBytes(24).toString('base64url'),
    KEY_ENCRYPTION_KEY: randomBytes(32).toString('base64'),
  };
  const envFile = join(TMP, 'test.env');
  writeFileSync(envFile, Object.entries(env).map(([k, v]) => `${k}=${v}`).join('\n'));

  // 1. Audio finto → HLS cifrato (codice della pipeline)
  const text = 'Questa è una prova locale. Il Worker deve servire testo, timing e audio cifrato!';
  const src = join(TMP, 'tone.mp3');
  await run('ffmpeg', ['-y', '-v', 'error', '-f', 'lavfi', '-i', 'sine=frequency=440:duration=25', src]);
  const hls = await encodeHls(src, TMP);
  const chars = [...text];
  const timing = buildTiming(text, { characters: chars, starts: chars.map((_, i) => i * 0.3), ends: chars.map((_, i) => (i + 1) * 0.3) }, 25);
  const w = wrapKey(hls.key, env.KEY_ENCRYPTION_KEY);
  const prefix = `stories/${ID}`;

  // 2. D1 locale: schema + racconto
  console.log('… migrazioni D1 locali');
  await wrangler(['d1', 'migrations', 'apply', 'riffteller', '--local', '--persist-to', PERSIST]);
  const today = new Intl.DateTimeFormat('sv-SE', { timeZone: 'Europe/Rome' }).format(new Date());
  const seed = `
INSERT INTO stories (id, type, date, title, artist, year, text, timing_json, duration_ms, tags, link_apple, link_youtube, link_spotify, hls_prefix, segment_count)
VALUES (${[ID, 'famous_song', today, 'Prova locale', 'Riff Teller', 1975, text, JSON.stringify(timing), timing.durationMs, '["rock","anni 70"]', 'https://music.apple.com/x', 'https://music.youtube.com/search?q=x', 'https://open.spotify.com/search/x', prefix, hls.segments.length].map(sqlStr).join(', ')});
INSERT INTO story_keys (story_id, key_enc, key_iv, hls_iv) VALUES (${[ID, w.keyEnc, w.keyIv, `0x${hls.iv.toString('hex')}`].map(sqlStr).join(', ')});
INSERT INTO stories (id, type, date, title, artist, year, text, timing_json, duration_ms, tags, hls_prefix, segment_count)
VALUES (${['fs-seconda-prova', 'famous_song', today, 'Seconda prova', 'Altra Band', 1984, 'Testo.', '{}', 1000, '["pop"]', 'stories/none', 0].map(sqlStr).join(', ')});
UPDATE stories SET artist_id = 'riff-teller', sources_json = '[{"title":"Fonte","url":"https://example.org/a"},{"title":"Scartata","url":"javascript:alert(1)"}]' WHERE id = ${sqlStr(ID)};
UPDATE stories SET format = 'intervista', script_json = '{"cast":[{"id":"A","name":"Anna"}],"lines":[{"who":"A","c0":0,"c1":6}]}' WHERE id = 'fs-seconda-prova';
INSERT INTO artists (id, name, kind, origin, formed_year, genres, members) VALUES ('riff-teller', 'Riff Teller', 'band', 'Italia', 1970, '["rock"]', '[{"name":"Voce","role":"voce","from":1970}]');
INSERT INTO artist_events (artist_id, year, month, kind, title) VALUES ('riff-teller', 1974, 6, 'album', 'Primo album');
`;
  writeFileSync(join(TMP, 'seed.sql'), seed);
  await wrangler(['d1', 'execute', 'riffteller', '--local', '--persist-to', PERSIST, '--file', join(TMP, 'seed.sql')]);

  // 3. KV locale
  console.log('… upload KV locale');
  for (const f of ['index.m3u8', ...hls.segments]) {
    await wrangler(['kv', 'key', 'put', `${prefix}/${f}`, '--binding', 'AUDIO', '--local', '--persist-to', PERSIST, '--path', join(hls.dir, f)]);
  }

  // 4. Avvio del Worker
  console.log('… avvio wrangler dev');
  const dev = spawn('wrangler', ['dev', '--port', String(PORT), '--ip', '127.0.0.1', '--persist-to', PERSIST, '--env-file', envFile, '--var', 'ALLOW_LOCALHOST:true'], { cwd: WORKER, shell, windowsHide: true });
  let devLog = '';
  dev.stdout.on('data', (d) => (devLog += d));
  dev.stderr.on('data', (d) => (devLog += d));
  try {
    for (let i = 0; i < 60; i++) {
      try { await fetch(`${BASE}/stories`); break; } catch { await new Promise((r) => setTimeout(r, 1000)); }
    }
    const H = { 'x-app-token': env.APP_TOKEN };

    // 5. Verifiche
    check('senza token → 401', (await fetch(`${BASE}/stories`)).status === 401);
    check('token sbagliato → 401', (await fetch(`${BASE}/stories`, { headers: { 'x-app-token': 'no' } })).status === 401);

    check('/today rimosso → 404', (await fetch(`${BASE}/today`, { headers: H })).status === 404);

    const facets = await (await fetch(`${BASE}/facets`, { headers: H })).json();
    check('/facets', facets.total === 2 && facets.decades.length === 2 && facets.genres.some((g) => g.genre === 'rock'), JSON.stringify(facets));

    const list = await fetch(`${BASE}/stories`, { headers: H });
    const lj = await list.json();
    check('/stories', lj.items?.length === 2);
    const dec = await (await fetch(`${BASE}/stories?decade=1970`, { headers: H })).json();
    check('/stories?decade=1970', dec.items?.length === 1 && dec.items[0].id === ID);
    const gen = await (await fetch(`${BASE}/stories?genre=pop`, { headers: H })).json();
    check('/stories?genre=pop', gen.items?.length === 1 && gen.items[0].genre === 'pop');
    check('decade non valido → 400', (await fetch(`${BASE}/stories?decade=1975`, { headers: H })).status === 400);
    const byYear = await (await fetch(`${BASE}/stories?sort=year`, { headers: H })).json();
    check('/stories?sort=year', byYear.items?.[0]?.year === 1975);
    const artists = await (await fetch(`${BASE}/artists`, { headers: H })).json();
    check('/artists', artists.items?.length === 1 && artists.items[0].id === 'riff-teller' && artists.items[0].hasCard, JSON.stringify(artists.items?.[0]));
    const artist = await (await fetch(`${BASE}/artists/riff-teller`, { headers: H })).json();
    check('/artists/:id', artist.members?.length === 1 && artist.events?.length === 1 && artist.stories?.[0]?.id === ID);
    check('/artists/:id inesistente → 404', (await fetch(`${BASE}/artists/nessuno`, { headers: H })).status === 404);
    const tl = await (await fetch(`${BASE}/timeline`, { headers: H })).json();
    check('/timeline senza filtro: solo racconti', tl.items.length === 2 && tl.items.every((i) => i.type === 'story'));
    const tla = await (await fetch(`${BASE}/timeline?artists=riff-teller`, { headers: H })).json();
    check('/timeline per artista: racconti + eventi in ordine', tla.items.map((i) => i.type + i.year).join() === 'event1974,story1975', tla.items.map((i) => i.type + i.year).join());
    check('/timeline più di 2 artisti → 400', (await fetch(`${BASE}/timeline?artists=a,b,c`, { headers: H })).status === 400);
    check('Cache-Control: no-store', list.headers.get('cache-control') === 'no-store');
    check('lista senza testo né chiavi', !('text' in lj.items[0]) && !JSON.stringify(lj).includes(w.keyEnc));

    const q = await (await fetch(`${BASE}/stories?q=prov`, { headers: H })).json();
    check('/stories?q= (FTS)', q.items?.some((s) => s.id === ID), `${q.items?.length} risultati`);

    const story = await (await fetch(`${BASE}/stories/${ID}`, { headers: H })).json();
    check('/stories/:id', story.text === text && story.timing?.words?.length > 0 && story.links?.apple);
    check('/stories/:id fonti (solo https)', story.sources?.length === 1 && story.sources[0].url === 'https://example.org/a');
    check('/stories/:id racconto senza copione', story.format === 'racconto' && story.script === null);
    const iv = await (await fetch(`${BASE}/stories?format=intervista`, { headers: H })).json();
    check('/stories?format=intervista', iv.items?.length === 1 && iv.items[0].id === 'fs-seconda-prova' && iv.items[0].format === 'intervista');
    const rc = await (await fetch(`${BASE}/stories?format=racconto`, { headers: H })).json();
    check('/stories?format=racconto', rc.items?.length === 1 && rc.items[0].id === ID);
    check('format non valido → 400', (await fetch(`${BASE}/stories?format=podcast`, { headers: H })).status === 400);
    const ivd = await (await fetch(`${BASE}/stories/fs-seconda-prova`, { headers: H })).json();
    check('/stories/:id copione', ivd.script?.cast?.[0]?.name === 'Anna' && ivd.script?.lines?.[0]?.c1 === 6);
    check('dettaglio senza chiave AES', !JSON.stringify(story).includes(w.keyEnc));

    const cors = await fetch(`${BASE}/stories`, { headers: { ...H, origin: 'https://evil.example' } });
    check('CORS origine estranea → 403', cors.status === 403);
    const pre = await fetch(`${BASE}/stories`, { method: 'OPTIONS', headers: { origin: 'http://localhost:5000' } });
    check('CORS localhost in dev', pre.headers.get('access-control-allow-origin') === 'http://localhost:5000');

    const st = await fetch(`${BASE}/stream/${ID}`, { headers: H });
    const m3u8 = await st.text();
    check('/stream', st.status === 200 && m3u8.includes('#EXT-X-KEY:METHOD=AES-128') && !m3u8.includes('riffteller-key'));
    check('/stream no-store', st.headers.get('cache-control') === 'no-store');

    const keyUrl = m3u8.match(/URI="([^"]+)"/)[1];
    const segUrl = m3u8.split('\n').find((l) => l.includes('/seg/'));
    const k = await fetch(keyUrl);
    const kb = Buffer.from(await k.arrayBuffer());
    check('/key firmata → chiave giusta', k.status === 200 && kb.equals(hls.key) && k.headers.get('cache-control') === 'no-store');
    check('/key senza firma → 403', (await fetch(`${BASE}/key/${ID}`)).status === 403);
    const badSig = keyUrl.replace(/sig=[^&]+/, 'sig=AAAA');
    check('/key firma alterata → 403', (await fetch(badSig)).status === 403);
    check('/key token sbagliato → 401', (await fetch(keyUrl, { headers: { 'x-app-token': 'no' } })).status === 401);
    const expired = keyUrl.replace(/exp=\d+/, 'exp=1000');
    check('/key scaduta → 403', (await fetch(expired)).status === 403);
    check('/seg firmato → 200', (await fetch(segUrl)).status === 200);
    check('/seg senza firma → 403', (await fetch(segUrl.split('?')[0])).status === 403);

    // 6. Riproduzione: ffmpeg legge lo stream HLS come farebbe un player
    const pl = join(TMP, 'stream.m3u8');
    writeFileSync(pl, m3u8);
    const out = join(TMP, 'decoded.wav');
    await run('ffmpeg', ['-y', '-v', 'error', '-protocol_whitelist', 'file,http,https,tcp,tls,crypto', '-i', pl, out]);
    const d = await ffprobeDuration(out);
    check('stream HLS decodificato end-to-end', Math.abs(d - 25) < 0.5, `${d.toFixed(2)} s`);
  } finally {
    dev.kill();
    if (shell) spawn('taskkill', ['/pid', String(dev.pid), '/T', '/F'], { windowsHide: true });
  }
  if (failures) {
    console.log('\n--- log wrangler dev ---\n' + devLog.slice(-3000));
    process.exit(1);
  }
  console.log('\nTutte le verifiche sono passate.');
  process.exit(0); // chiude anche i figli di wrangler dev rimasti agganciati
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
