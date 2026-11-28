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

export function prepareStory(raw) {
  const errors = [];
  const s = { ...raw, type: raw.type ?? 'famous_song' };
  if (s.type !== 'famous_song') errors.push('type deve essere famous_song');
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
  s.id = `fs-${slug(s.title)}-${slug(s.artist)}`;
  s.artist_id = slug(s.artist);
  s.wordCount = s.text.split(/\s+/).filter(Boolean).length;
  if (errors.length) throw new Error(`story.json non valido:\n- ${errors.join('\n- ')}`);
  return s;
}
