// Carta d'identità di un artista ed eventi per la linea del tempo.
// Si crea solo per artisti che hanno già (o stanno per avere) un racconto.
//
// output/artists/<id>.json
// {
//   "name": "Queen",
//   "kind": "band" | "solista",
//   "origin": "Londra, Regno Unito",
//   "formedYear": 1970,
//   "endedYear": null,
//   "genres": ["rock", "hard rock"],
//   "summary": "2-4 frasi in italiano.",
//   "members": [ { "name": "Freddie Mercury", "role": "voce, pianoforte", "from": 1970, "to": 1991 } ],
//   "events": [ { "year": 1975, "month": 11, "kind": "album", "title": "Esce A Night at the Opera", "description": "…", "source": "https://…" } ],
//   "sources": ["https://…"]
// }
import { slug } from './story.mjs';

const KINDS = new Set(['album', 'concerto', 'formazione', 'premio', 'altro']);

export function prepareArtist(raw) {
  const errors = [];
  const a = { ...raw };
  if (!a.name?.trim()) errors.push('name mancante');
  a.id = slug(a.name);
  a.kind = a.kind ?? 'band';
  if (!['band', 'solista'].includes(a.kind)) errors.push('kind deve essere band o solista');
  for (const k of ['formedYear', 'endedYear']) {
    if (a[k] != null && !Number.isInteger(a[k])) errors.push(`${k} deve essere un anno intero`);
  }
  a.genres = Array.isArray(a.genres) ? a.genres.map((g) => String(g).toLowerCase()) : [];
  a.members = Array.isArray(a.members) ? a.members : [];
  for (const m of a.members) {
    if (!m.name) errors.push(`componente senza nome: ${JSON.stringify(m)}`);
    if (m.from != null && !Number.isInteger(m.from)) errors.push(`componente ${m.name}: from non valido`);
    if (m.to != null && !Number.isInteger(m.to)) errors.push(`componente ${m.name}: to non valido`);
  }
  a.events = Array.isArray(a.events) ? a.events : [];
  for (const e of a.events) {
    if (!Number.isInteger(e.year)) errors.push(`evento senza anno: ${e.title}`);
    if (!KINDS.has(e.kind)) errors.push(`evento "${e.title}": kind deve essere ${[...KINDS].join(', ')}`);
    if (!e.title?.trim()) errors.push('evento senza titolo');
    if (e.month != null && !(Number.isInteger(e.month) && e.month >= 1 && e.month <= 12)) errors.push(`evento "${e.title}": month non valido`);
  }
  a.sources = Array.isArray(a.sources) ? a.sources : [];
  if (errors.length) throw new Error(`scheda artista non valida:\n- ${errors.join('\n- ')}`);
  return a;
}
