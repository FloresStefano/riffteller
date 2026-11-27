#!/usr/bin/env node
// Cerca i link ufficiali di una canzone, per l'anteprima prima della pubblicazione.
//   node pipeline/links.mjs "<titolo>" "<artista>"
import { loadConfig } from './lib/config.mjs';
import { findSongLinks } from './lib/links.mjs';

const [title, artist] = process.argv.slice(2);
try {
  if (!title || !artist) throw new Error('Uso: node pipeline/links.mjs "<titolo>" "<artista>"');
  const cfg = loadConfig();
  const links = await findSongLinks(title, artist, cfg.youtubeApiKey);
  console.log(JSON.stringify(links, null, 2));
} catch (e) {
  console.error(`✗ ${e.message}`);
  process.exit(1);
}
