#!/usr/bin/env node
// Pubblica un racconto: voce → timing → HLS cifrato → Workers KV → link → D1.
//
//   node pipeline/publish.mjs <story.json> [--dry-run] [--replace]
//
// --dry-run  si ferma dopo l'HLS locale: niente upload né D1 (la voce viene
//            comunque generata, e riusata ai lanci successivi)
// --replace  sostituisce un racconto con lo stesso id già presente in D1
//
// I file intermedi vanno in output/<id>/. Se il testo non è cambiato, l'audio
// già generato viene riusato e non si consumano crediti ElevenLabs.
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { loadConfig, OUTPUT_DIR } from './lib/config.mjs';
import { deleteStory, insertStory, publishedEvents, storyExists } from './lib/d1.mjs';
import { encodeHls } from './lib/hls.mjs';
import { wrapKey } from './lib/keywrap.mjs';
import { findSongLinks } from './lib/links.mjs';
import { ffprobeDuration } from './lib/proc.mjs';
import { uploadHls } from './lib/kv.mjs';
import { prepareStory } from './lib/story.mjs';
import { buildTiming } from './lib/timing.mjs';
import { textToSpeech } from './lib/tts.mjs';

const args = process.argv.slice(2);
const file = args.find((a) => !a.startsWith('--'));
const dryRun = args.includes('--dry-run');
const replace = args.includes('--replace');

async function main() {
  if (!file) throw new Error('Uso: node pipeline/publish.mjs <story.json> [--dry-run] [--replace]');
  const cfg = loadConfig();
  const story = prepareStory(JSON.parse(readFileSync(resolve(file), 'utf8')));
  const outDir = join(OUTPUT_DIR, story.id);
  mkdirSync(outDir, { recursive: true });
  writeFileSync(join(outDir, 'story.json'), JSON.stringify(story, null, 2));

  console.log(`▶ ${story.id} – «${story.title}»${dryRun ? ' (prova locale)' : ''}`);
  console.log(`  ${story.wordCount} parole, circa ${(story.wordCount / 150).toFixed(1)} minuti di lettura`);

  // 1. Controlli su D1 prima di spendere crediti
  if (!dryRun) {
    if ((await storyExists(cfg, story.id)) && !replace) {
      throw new Error(`Esiste già un racconto con id ${story.id}. Usa --replace per sostituirlo.`);
    }
    if (story.type === 'accadde_oggi') {
      const used = new Set((await publishedEvents(cfg, story.month_day)).filter((e) => e.story_id !== story.id).map((e) => e.event_key));
      const dup = story.events.filter((e) => used.has(e.key));
      if (dup.length) throw new Error(`Eventi già pubblicati per il ${story.month_day}: ${dup.map((e) => e.key).join(', ')}`);
    }
  }

  // 2. Link alla canzone originale (solo Famous Song)
  if (story.type === 'famous_song') {
    if (!story.links?.apple && !story.links?.youtube) {
      console.log('▶ Link ufficiali');
      const found = await findSongLinks(story.title, story.artist, cfg.youtubeApiKey);
      story.links = { apple: found.apple, youtube: found.youtube, spotify: found.spotify };
    }
    console.log(`  Apple: ${story.links.apple || '—'}\n  YouTube: ${story.links.youtube}\n  Spotify: ${story.links.spotify}`);
  }

  // 3. Voce (riusata se il testo non è cambiato)
  const textHash = createHash('sha256').update(`${cfg.elevenlabs.voiceId}|${cfg.elevenlabs.modelId}|${story.text}`).digest('hex');
  const alignPath = join(outDir, 'alignment.json');
  const audioPath = join(outDir, 'narration.mp3');
  let alignment;
  const cached = existsSync(alignPath) && existsSync(audioPath) ? JSON.parse(readFileSync(alignPath, 'utf8')) : null;
  if (cached?.textHash === textHash) {
    console.log('▶ Voce: riuso l’audio già generato');
    alignment = cached.alignment;
  } else {
    console.log('▶ Voce (ElevenLabs)');
    ({ alignment } = await textToSpeech(cfg.elevenlabs, story.text, outDir));
    writeFileSync(alignPath, JSON.stringify({ textHash, alignment }));
  }

  // 4. Timing per parola e frase
  const duration = await ffprobeDuration(audioPath);
  const timing = buildTiming(story.text, alignment, duration);
  writeFileSync(join(outDir, 'timing.json'), JSON.stringify(timing));
  console.log(`▶ Timing: ${timing.words.length} parole, ${timing.sentences.length} frasi, ${(timing.durationMs / 60000).toFixed(2)} min`);

  // 5. HLS cifrato
  console.log('▶ HLS AES-128');
  const hls = await encodeHls(audioPath, outDir);
  console.log(`  ${hls.segments.length} segmenti in ${hls.dir}`);
  const wrapped = wrapKey(hls.key, cfg.kek);
  hls.key.fill(0);

  if (dryRun) {
    console.log('✓ Prova locale completata: niente upload né D1.');
    return;
  }

  // 6. Upload su Workers KV
  const prefix = `stories/${story.id}`;
  console.log('▶ Upload Workers KV');
  await uploadHls(cfg, prefix, hls);

  // 7. D1
  console.log('▶ D1');
  if (replace) await deleteStory(cfg, story.id);
  await insertStory(
    cfg,
    {
      id: story.id,
      type: story.type,
      date: story.date,
      month_day: story.month_day,
      title: story.title,
      artist: story.artist,
      year: story.year,
      text: story.text,
      timing_json: JSON.stringify(timing),
      duration_ms: timing.durationMs,
      tags: JSON.stringify(story.tags),
      link_apple: story.links?.apple,
      link_youtube: story.links?.youtube,
      link_spotify: story.links?.spotify,
      hls_prefix: prefix,
      segment_count: hls.segments.length,
    },
    { ...wrapped, hlsIv: `0x${hls.iv.toString('hex')}` },
    story.events,
  );
  console.log(`✓ Pubblicato: ${story.id}`);
}

main().catch((e) => {
  console.error(`✗ ${e.message}`);
  process.exit(1);
});
