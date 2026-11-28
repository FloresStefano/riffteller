// Validazione del file story.json scritto da Claude Code dopo l'approvazione
// dell'anteprima, e calcolo dei campi derivati (id, data).
//
// {
//   "type": "famous_song",    // facoltativo: Riff Teller ha solo la sezione Famous Song
//   "title": "…",
//   "artist": "…",
//   "year": 1975,             // anno della canzone (serve per il filtro per decennio)
//   "date": "2026-11-27",     // facoltativo: data di pubblicazione (default oggi, Europe/Rome)
//   "text": "…",              // testo da leggere, paragrafi separati da una riga vuota
//   "tags": ["rock", "anni 70"],   // il PRIMO tag è il genere principale (filtro nell'app)
//   "links": { "apple": "…", "youtube": "…", "spotify": "…" },  // facoltativo: se manca vengono cercati
//   "sources": [ { "title": "Wikipedia – Thunderstruck", "url": "https://…" } ]
//                             // fonti usate: mostrate sotto il testo, non lette dalla voce
// }
//
// Intervista a più voci: "format": "intervista", senza "text" ma con
//   "cast":  [{ "id": "CONDUTTRICE", "name": "…", "role": "…", "age": 45,
//               "voice": "<voice_id ElevenLabs>", "design": "descrizione per Voice Design" }],
//   "lines": [{ "who": "CONDUTTRICE", "text": "[warmly] …" }]
// Le indicazioni tra parentesi quadre vanno in inglese (eleven_v3 le interpreta).
// Il testo mostrato viene ricavato dalle battute, senza indicazioni.

import { buildScriptText } from './dialogue.mjs';

export const FORMATS = ['racconto', 'intervista'];

export function slug(s) {
  return (s || '')
    .normalize('NFD')
    .replace(/[̀-ͯ]/g, '')
    .toLowerCase()
    .replace(/&/g, ' and ')
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '')
    .slice(0, 60);
}

export function todayRome() {
  return new Intl.DateTimeFormat('sv-SE', { timeZone: 'Europe/Rome' }).format(new Date());
}

/** Fonti del racconto: titolo leggibile e link https. Obbligatorie, almeno una. */
export function prepareSources(raw, errors = []) {
  const list = Array.isArray(raw) ? raw : [];
  if (!list.length) errors.push('sources vuoto: indica le fonti usate ({ title, url })');
  return list.map((x, i) => {
    const title = String(x?.title ?? '').trim();
    const url = String(x?.url ?? '').trim();
    if (!title) errors.push(`fonte ${i + 1}: title mancante`);
    if (!/^https:\/\/\S+$/.test(url)) errors.push(`fonte ${i + 1}: url deve iniziare con https://`);
    return { title, url };
  });
}

/** Controlla cast e battute e ricava il testo mostrato (s.text) e le posizioni (s.script). */
function prepareInterview(s, errors) {
  const cast = Array.isArray(s.cast) ? s.cast : [];
  const lines = Array.isArray(s.lines) ? s.lines : [];
  if (!cast.length) errors.push('cast vuoto');
  if (!lines.length) errors.push('lines vuoto');
  const byId = new Map();
  for (const c of cast) {
    if (!c?.id || !c?.name) errors.push('ogni personaggio del cast vuole id e name');
    else if (!c.voice) errors.push(`${c.id}: manca la voce (voice_id ElevenLabs)`);
    else byId.set(c.id, c);
  }
  for (const [i, l] of lines.entries()) {
    if (!byId.has(l?.who)) errors.push(`battuta ${i + 1}: «${l?.who}» non è nel cast`);
    if (!String(l?.text ?? '').trim()) errors.push(`battuta ${i + 1}: testo vuoto`);
  }
  if (errors.length) return;
  const { text, ranges } = buildScriptText(lines);
  s.text = text;
  s.script = {
    cast: cast.map((c) => ({ id: c.id, name: c.name, role: c.role ?? null })),
    lines: ranges,
  };
  s.dialogue = lines.map((l) => ({ who: l.who, text: String(l.text).trim(), voice: byId.get(l.who).voice }));
}

export function prepareStory(raw) {
  const errors = [];
  const s = { ...raw, type: raw.type ?? 'famous_song', format: raw.format ?? 'racconto' };
  if (s.type !== 'famous_song') errors.push('type deve essere famous_song');
  if (!FORMATS.includes(s.format)) errors.push(`format deve essere ${FORMATS.join(' o ')}`);
  if (s.format === 'intervista') prepareInterview(s, errors);
  if (!s.title?.trim()) errors.push('title mancante');
  if (!s.artist?.trim()) errors.push('artist mancante');
  if (!s.text?.trim()) errors.push('text mancante');
  if (!Number.isInteger(s.year)) errors.push('year mancante o non intero (serve per il filtro per decennio)');
  s.text = (s.text || '').replace(/\r\n/g, '\n').trim();
  s.date = s.date || todayRome();
  if (!/^\d{4}-\d{2}-\d{2}$/.test(s.date)) errors.push('date deve essere YYYY-MM-DD');
  s.tags = Array.isArray(s.tags) ? s.tags.map((t) => String(t).trim().toLowerCase()).filter(Boolean) : [];
  if (!s.tags.length) errors.push('tags vuoto: il primo tag è il genere principale');
  s.sources = prepareSources(s.sources, errors);
  s.id = `${s.format === 'intervista' ? 'iv' : 'fs'}-${slug(s.title)}-${slug(s.artist)}`;
  s.artist_id = slug(s.artist);
  s.wordCount = s.text.split(/\s+/).filter(Boolean).length;
  if (errors.length) throw new Error(`story.json non valido:\n- ${errors.join('\n- ')}`);
  return s;
}
