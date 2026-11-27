// Validazione del file story.json scritto da Claude Code dopo l'approvazione
// dell'anteprima, e calcolo dei campi derivati (id, date).
//
// {
//   "type": "famous_song" | "accadde_oggi",
//   "title": "…",
//   "artist": "…",            // obbligatorio per famous_song
//   "year": 1975,             // anno della canzone (famous_song)
//   "date": "2026-11-27",     // facoltativo: data di pubblicazione (default oggi, Europe/Rome)
//   "text": "…",              // testo da leggere, paragrafi separati da una riga vuota
//   "tags": ["rock", "anni 70"],
//   "links": { "apple": "…", "youtube": "…", "spotify": "…" },   // facoltativo: se manca vengono cercati
//   "events": [ { "year": 1969, "label": "…", "key": "1969-woodstock" } ]   // solo accadde_oggi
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

export function prepareStory(raw) {
  const errors = [];
  const s = { ...raw };
  if (!['famous_song', 'accadde_oggi'].includes(s.type)) errors.push('type deve essere famous_song o accadde_oggi');
  if (!s.title?.trim()) errors.push('title mancante');
  if (!s.text?.trim()) errors.push('text mancante');
  s.text = (s.text || '').replace(/\r\n/g, '\n').trim();
  s.date = s.date || todayRome();
  if (!/^\d{4}-\d{2}-\d{2}$/.test(s.date)) errors.push('date deve essere YYYY-MM-DD');
  s.tags = Array.isArray(s.tags) ? s.tags.map(String) : [];

  if (s.type === 'famous_song') {
    if (!s.artist?.trim()) errors.push('artist mancante (obbligatorio per famous_song)');
    if (s.year != null && !Number.isInteger(s.year)) errors.push('year deve essere un intero');
    s.month_day = null;
    s.events = [];
    s.id = `fs-${slug(s.title)}-${slug(s.artist)}`;
  } else if (s.type === 'accadde_oggi') {
    s.month_day = s.date.slice(5);
    s.events = Array.isArray(s.events) ? s.events : [];
    if (s.events.length < 2 || s.events.length > 4) errors.push('accadde_oggi richiede da 2 a 4 eventi');
    for (const ev of s.events) {
      if (!Number.isInteger(ev.year) || !ev.label) errors.push(`evento non valido: ${JSON.stringify(ev)}`);
      ev.key = ev.key ? slug(ev.key) : `${ev.year}-${slug(ev.label)}`;
    }
    s.artist = null;
    s.year = null;
    s.id = `ao-${s.date}`;
  }

  const words = s.text.split(/\s+/).filter(Boolean).length;
  s.wordCount = words;
  if (errors.length) throw new Error(`story.json non valido:\n- ${errors.join('\n- ')}`);
  return s;
}
