#!/usr/bin/env node
// Worker locale con dati dimostrativi, per provare l'app senza Cloudflare né
// ElevenLabs. Usa i valori di worker/.dev.vars; l'audio è un tono sintetico
// (cifrato con la pipeline vera) e il timing è simulato.
//
//   node worker/scripts/demo-local.mjs        → http://127.0.0.1:8788
//
// L'app web va avviata con API_BASE_URL=http://127.0.0.1:8788 e l'APP_TOKEN
// di worker/.dev.vars.
import { spawn } from 'node:child_process';
import { mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { checkSecrets } from '../../pipeline/check-secrets.mjs';
import { encodeHls } from '../../pipeline/lib/hls.mjs';
import { wrapKey } from '../../pipeline/lib/keywrap.mjs';
import { run } from '../../pipeline/lib/proc.mjs';
import { buildTiming } from '../../pipeline/lib/timing.mjs';

const WORKER = join(fileURLToPath(import.meta.url), '..', '..');
const ROOT = join(WORKER, '..');
const TMP = join(ROOT, 'output', '_demo-local');
const PERSIST = join(TMP, 'state');
const PORT = 8788;
const shell = process.platform === 'win32';
const wrangler = (args) => run('wrangler', args, { cwd: WORKER, shell });
const sql = (s) => (s == null ? 'NULL' : `'${String(s).replace(/'/g, "''")}'`);

const DEMO_TEXT = `Benvenuti su Riff Teller, il posto dove le canzoni diventano storie. Questo è un episodio dimostrativo, con un tono al posto della voce narrante.

Mentre ascolti, il testo si accende frase dopo frase. La parola che sto pronunciando brilla di luce al neon, come le scritte dei vecchi studi televisivi.

Tocca una frase qualsiasi e l'audio salta esattamente a quel punto. Puoi anche rallentare o accelerare il racconto con il selettore di velocità.

Sotto il player trovi i pulsanti per ascoltare la canzone originale sulle piattaforme ufficiali. Qui dentro, invece, c'è solo la nostra voce.

E adesso, alza il volume: la prossima storia sta per cominciare.`;

// Titoli e artisti inventati: servono solo a provare griglia e filtri.
const FAMOUS = [
  ['Canzone dimostrativa', 'Riff Teller', 1975, 'rock'],
  ['Notte al neon', 'Gli Esempi', 1991, 'pop'],
  ['Videoclip in VHS', 'Band di Prova', 1994, 'rock'],
  ['Ritornello immaginario', 'Artista Fittizio', 1987, 'pop'],
  ['Onde FM', 'Le Frequenze', 1998, 'elettronica'],
  ['Valvole calde', 'Trio Ampli', 1969, 'blues'],
  ['Piano bar', 'Il Pianista', 1963, 'jazz'],
  ['Strada polverosa', 'I Viaggiatori', 1972, 'folk'],
  ['Basso continuo', 'Funk Club', 1979, 'funk'],
];

function readDevVars() {
  checkSecrets('worker');
  const out = {};
  for (const line of readFileSync(join(WORKER, '.dev.vars'), 'utf8').split(/\r?\n/)) {
    const m = line.match(/^([A-Z_]+)=(.*)$/);
    if (m) out[m[1]] = m[2].trim();
  }
  return out;
}

async function main() {
  const env = readDevVars();
  rmSync(TMP, { recursive: true, force: true });
  mkdirSync(TMP, { recursive: true });

  const durationSec = 60;
  const src = join(TMP, 'tone.mp3');
  await run('ffmpeg', ['-y', '-v', 'error', '-f', 'lavfi', '-i', `sine=frequency=330:duration=${durationSec}`, '-af', 'volume=0.15', src]);
  const hls = await encodeHls(src, TMP);
  const chars = [...DEMO_TEXT];
  const per = durationSec / chars.length;
  const timing = buildTiming(DEMO_TEXT, { characters: chars, starts: chars.map((_, i) => i * per), ends: chars.map((_, i) => (i + 1) * per) }, durationSec);
  const w = wrapKey(hls.key, env.KEY_ENCRYPTION_KEY);
  const prefix = 'stories/demo';

  const now = new Date();
  const ymd = (d) => new Intl.DateTimeFormat('sv-SE', { timeZone: 'Europe/Rome' }).format(d);
  const rows = [];
  const add = (r) => rows.push(r);

  FAMOUS.forEach(([title, artist, year, genre], i) => {
    const id = `fs-demo-${i}`;
    add({ id, type: 'famous_song', date: ymd(new Date(now - i * 86400000)), title, artist, year, tags: [genre, 'demo'],
      links: [`https://music.apple.com/it/search?term=${encodeURIComponent(title)}`, `https://music.youtube.com/search?q=${encodeURIComponent(title)}`, `https://open.spotify.com/search/${encodeURIComponent(title)}`] });
  });

  let seed = '';
  for (const r of rows) {
    seed += `INSERT INTO stories (id, type, date, title, artist, year, text, timing_json, duration_ms, tags, link_apple, link_youtube, link_spotify, hls_prefix, segment_count) VALUES (${[
      r.id, r.type, r.date, r.title, r.artist, r.year, DEMO_TEXT, JSON.stringify(timing), timing.durationMs,
      JSON.stringify(r.tags), r.links?.[0], r.links?.[1], r.links?.[2], prefix, hls.segments.length,
    ].map(sql).join(', ')});\n`;
    seed += `INSERT INTO story_keys (story_id, key_enc, key_iv, hls_iv) VALUES (${[r.id, w.keyEnc, w.keyIv, `0x${hls.iv.toString('hex')}`].map(sql).join(', ')});\n`;
  }
  writeFileSync(join(TMP, 'seed.sql'), seed);

  console.log('… D1 locale');
  await wrangler(['d1', 'migrations', 'apply', 'riffteller', '--local', '--persist-to', PERSIST]);
  await wrangler(['d1', 'execute', 'riffteller', '--local', '--persist-to', PERSIST, '--file', join(TMP, 'seed.sql')]);
  console.log('… KV locale');
  for (const f of ['index.m3u8', ...hls.segments]) {
    await wrangler(['kv', 'key', 'put', `${prefix}/${f}`, '--binding', 'AUDIO', '--local', '--persist-to', PERSIST, '--path', join(hls.dir, f)]);
  }

  console.log(`… Worker su http://127.0.0.1:${PORT}`);
  const dev = spawn('wrangler', ['dev', '--port', String(PORT), '--ip', '127.0.0.1', '--persist-to', PERSIST, '--var', 'ALLOW_LOCALHOST:true'], { cwd: WORKER, shell, stdio: 'inherit' });
  dev.on('exit', (code) => process.exit(code ?? 0));
}

main().catch((e) => {
  console.error(e.message || e);
  process.exit(1);
});
