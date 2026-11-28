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
import { buildScriptText } from '../../pipeline/lib/dialogue.mjs';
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

// Titoli e artisti inventati: servono solo a provare griglia, filtri,
// pagina artista e linea del tempo. Alcuni artisti hanno più canzoni.
const FAMOUS = [
  ['Fiamme sul palco', 'I Fulmini', 1973, 'hard rock'],
  ['Ballata della forgia', 'I Fulmini', 1976, 'hard rock'],
  ['Ultimo bis', 'I Fulmini', 1984, 'hard rock'],
  ['Notte al neon', 'Gli Esempi', 1981, 'pop'],
  ['Videoclip in VHS', 'Gli Esempi', 1986, 'pop'],
  ['Valvole calde', 'Trio Ampli', 1969, 'blues'],
  ['Piano bar', 'Il Pianista', 1963, 'jazz'],
  ['Strada polverosa', 'I Viaggiatori', 1972, 'folk'],
  ['Onde FM', 'Le Frequenze', 1998, 'elettronica'],
];

const DEMO_ARTISTS = [
  {
    id: 'i-fulmini', name: 'I Fulmini', kind: 'band', origin: 'Torino, Italia', formed_year: 1970, ended_year: 1989,
    genres: ['hard rock'], summary: 'Band inventata per la demo: chitarre pesanti, palchi in fiamme e tre album leggendari.',
    members: [
      { name: 'Rocco Tuono', role: 'voce', from: 1970, to: 1989 },
      { name: 'Lia Saetta', role: 'chitarra', from: 1970, to: 1989 },
      { name: 'Bruno Basso', role: 'basso', from: 1970, to: 1978 },
      { name: 'Ettore Eco', role: 'basso', from: 1978, to: 1989 },
    ],
    events: [
      [1970, 3, 'formazione', 'Nascono I Fulmini', 'Tre amici in una cantina di Torino.'],
      [1973, 5, 'album', 'Esce il primo album', 'Registrato in due settimane.'],
      [1976, 9, 'album', 'Esce «Forgia»', null],
      [1978, 1, 'formazione', 'Bruno Basso lascia la band', 'Al suo posto arriva Ettore Eco.'],
      [1981, 7, 'concerto', 'Il concerto sotto la pioggia', '40.000 persone allo stadio.'],
      [1989, 12, 'altro', 'Lo scioglimento', null],
    ],
  },
  {
    id: 'gli-esempi', name: 'Gli Esempi', kind: 'band', origin: 'Milano, Italia', formed_year: 1979, ended_year: null,
    genres: ['pop'], summary: 'Duo pop inventato per la demo, re delle classifiche degli anni Ottanta.',
    members: [ { name: 'Anna Prova', role: 'voce', from: 1979, to: null }, { name: 'Marco Test', role: 'tastiere', from: 1979, to: null } ],
    events: [
      [1979, null, 'formazione', 'Nascono Gli Esempi', null],
      [1983, 4, 'premio', "Primo disco d'oro", null],
      [1986, 2, 'concerto', 'Tour europeo', '30 date in due mesi.'],
    ],
  },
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
  const slug = (s) => s.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '');
  const add = (r) => rows.push(r);

  FAMOUS.forEach(([title, artist, year, genre], i) => {
    const id = `fs-demo-${i}`;
    add({ id, type: 'famous_song', date: ymd(new Date(now - i * 86400000)), title, artist, year, tags: [genre, 'demo'],
      links: [`https://music.apple.com/it/search?term=${encodeURIComponent(title)}`, `https://music.youtube.com/search?q=${encodeURIComponent(title)}`, `https://open.spotify.com/search/${encodeURIComponent(title)}`] });
  });

  // Un'intervista dimostrativa a tre voci (stesso tono al posto delle voci).
  {
    const { text, ranges } = buildScriptText([
      { who: 'C', text: '[warmly] Siamo in un bar sul porto, dove tutto è cominciato. Con me c’è Rosa, che quella sera serviva ai tavoli.' },
      { who: 'R', text: '[laughs] Serviva è una parola grossa. Correvo! Il locale era pieno di musicisti e nessuno pagava.' },
      { who: 'T', text: '[interrupting] Io pagavo sempre, Rosa. Ero il tecnico del suono, me lo ricordo bene.' },
      { who: 'C', text: 'Tommaso, allora tecnico del suono di ventisei anni, quella notte ha registrato tutto.' },
      { who: 'T', text: '[sighs] Su un registratore a nastro prestato. E il nastro, poi, è sparito.' },
    ]);
    const ch = [...text];
    const per = durationSec / ch.length;
    add({
      id: 'iv-demo-0', type: 'famous_song', format: 'intervista', date: ymd(now), title: 'Il nastro perduto', artist: 'I Fulmini', year: 1977,
      tags: ['rock', 'demo'], text,
      timing: buildTiming(text, { characters: ch, starts: ch.map((_, i) => i * per), ends: ch.map((_, i) => (i + 1) * per) }, durationSec),
      script: { cast: [{ id: 'C', name: 'Conduttrice', role: 'Riff Teller' }, { id: 'R', name: 'Rosa', role: 'cameriera' }, { id: 'T', name: 'Tommaso', role: 'tecnico del suono' }], lines: ranges },
    });
  }

  let seed = '';
  for (const r of rows) {
    seed += `INSERT INTO stories (id, type, date, title, artist, artist_id, year, text, timing_json, duration_ms, tags, link_apple, link_youtube, link_spotify, hls_prefix, segment_count, sources_json, format, script_json) VALUES (${[
      r.id, r.type, r.date, r.title, r.artist, slug(r.artist), r.year, r.text ?? DEMO_TEXT, JSON.stringify(r.timing ?? timing), (r.timing ?? timing).durationMs,
      JSON.stringify(r.tags), r.links?.[0], r.links?.[1], r.links?.[2], prefix, hls.segments.length,
      JSON.stringify([{ title: 'Wikipedia – Riff Teller (demo)', url: 'https://it.wikipedia.org/wiki/Rock' }, { title: 'Official Charts (demo)', url: 'https://www.officialcharts.com/' }]),
      r.format ?? 'racconto', r.script ? JSON.stringify(r.script) : null,
    ].map(sql).join(', ')});\n`;
    seed += `INSERT INTO story_keys (story_id, key_enc, key_iv, hls_iv) VALUES (${[r.id, w.keyEnc, w.keyIv, `0x${hls.iv.toString('hex')}`].map(sql).join(', ')});\n`;
  }
  for (const a of DEMO_ARTISTS) {
    seed += `INSERT INTO artists (id, name, kind, origin, formed_year, ended_year, genres, summary, members) VALUES (${[a.id, a.name, a.kind, a.origin, a.formed_year, a.ended_year, JSON.stringify(a.genres), a.summary, JSON.stringify(a.members)].map(sql).join(', ')});
`;
    for (const [year, month, kind, title, description] of a.events) {
      seed += `INSERT INTO artist_events (artist_id, year, month, kind, title, description) VALUES (${[a.id, year, month, kind, title, description].map(sql).join(', ')});
`;
    }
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
