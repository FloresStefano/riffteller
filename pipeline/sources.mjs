#!/usr/bin/env node
// Aggiorna solo le fonti di un racconto già pubblicato (nessun credito, niente audio).
//   node pipeline/sources.mjs output/<id>/story.json
import { readFileSync } from 'node:fs';
import { loadConfig } from './lib/config.mjs';
import { updateSources } from './lib/d1.mjs';
import { prepareStory } from './lib/story.mjs';

const file = process.argv[2];
if (!file) {
  console.error('Uso: node pipeline/sources.mjs output/<id>/story.json');
  process.exit(1);
}
const story = prepareStory(JSON.parse(readFileSync(file, 'utf8')));
await updateSources(loadConfig(), story.id, story.sources);
console.log(`✓ ${story.id}: ${story.sources.length} fonti aggiornate`);
