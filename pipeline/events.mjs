#!/usr/bin/env node
// Elenca gli eventi di Accadde oggi già pubblicati per una data, per non ripeterli.
//   node pipeline/events.mjs [MM-DD]      (default: oggi, Europe/Rome)
import { loadConfig } from './lib/config.mjs';
import { publishedEvents } from './lib/d1.mjs';
import { todayRome } from './lib/story.mjs';

try {
  const md = process.argv[2] || todayRome().slice(5);
  if (!/^\d{2}-\d{2}$/.test(md)) throw new Error('Formato data: MM-DD (es. 11-27)');
  const cfg = loadConfig();
  const rows = await publishedEvents(cfg, md);
  if (!rows.length) console.log(`Nessun evento pubblicato per il ${md}.`);
  for (const r of rows) console.log(`${r.year}  ${r.event_key}  – ${r.label}  (${r.story_id}, ${r.date})`);
} catch (e) {
  console.error(`✗ ${e.message}`);
  process.exit(1);
}
