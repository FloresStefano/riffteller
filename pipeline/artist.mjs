#!/usr/bin/env node
// Pubblica (o aggiorna) la carta d'identità di un artista e i suoi eventi.
//   node pipeline/artist.mjs output/artists/<id>.json
// Gli eventi dell'artista vengono sostituiti in blocco. Non consuma crediti.
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { prepareArtist } from './lib/artist.mjs';
import { loadConfig } from './lib/config.mjs';
import { query } from './lib/d1.mjs';

async function main() {
  const file = process.argv[2];
  if (!file) throw new Error('Uso: node pipeline/artist.mjs output/artists/<id>.json');
  const cfg = loadConfig();
  const a = prepareArtist(JSON.parse(readFileSync(resolve(file), 'utf8')));

  const stories = await query(cfg, 'SELECT count(*) AS n FROM stories WHERE artist_id = ?', [a.id]);
  if (!stories[0]?.n) console.log(`  ! ${a.name} non ha ancora racconti: la scheda comparirà dopo il primo.`);

  await query(
    cfg,
    `INSERT INTO artists (id, name, kind, origin, formed_year, ended_year, genres, summary, members, sources, updated_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, datetime('now'))
     ON CONFLICT(id) DO UPDATE SET name = excluded.name, kind = excluded.kind, origin = excluded.origin,
       formed_year = excluded.formed_year, ended_year = excluded.ended_year, genres = excluded.genres,
       summary = excluded.summary, members = excluded.members, sources = excluded.sources, updated_at = excluded.updated_at`,
    [a.id, a.name, a.kind, a.origin ?? null, a.formedYear ?? null, a.endedYear ?? null,
      JSON.stringify(a.genres), a.summary ?? null, JSON.stringify(a.members), JSON.stringify(a.sources)],
  );
  await query(cfg, 'DELETE FROM artist_events WHERE artist_id = ?', [a.id]);
  for (const e of a.events) {
    await query(
      cfg,
      'INSERT INTO artist_events (artist_id, year, month, day, kind, title, description, source) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      [a.id, e.year, e.month ?? null, e.day ?? null, e.kind, e.title, e.description ?? null, e.source ?? null],
    );
  }
  console.log(`✓ ${a.name}: scheda e ${a.events.length} eventi pubblicati (id ${a.id})`);
}

main().catch((e) => {
  console.error(`✗ ${e.message}`);
  process.exit(1);
});
