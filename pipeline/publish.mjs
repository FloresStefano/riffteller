#!/usr/bin/env node
// Pubblica un racconto: voce → timing → sigla → HLS cifrato → Workers KV → link → D1.
//
//   node pipeline/publish.mjs <story.json> [--dry-run] [--replace] [--senza-sigla]
//
// --dry-run      si ferma dopo l'HLS locale: niente upload né D1 (la voce viene
//                comunque generata, e riusata ai lanci successivi)
// --replace      sostituisce un racconto con lo stesso id già presente in D1
//                (utile anche per rimettere la sigla nuova: la voce non si rigenera)
// --senza-sigla  pubblica solo la voce, senza testa e coda musicale
// --rigenera-voce rifà la voce con ElevenLabs anche se il testo non è cambiato
//                (consuma crediti: serve solo se hai cambiato voce)
//
// I file intermedi vanno in output/<id>/. Se il testo non è cambiato, l'audio
// già generato viene riusato e non si consumano crediti ElevenLabs.
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { loadConfig, OUTPUT_DIR } from './lib/config.mjs';
import { deleteStory, insertStory, storyExists } from './lib/d1.mjs';
import { encodeHls } from './lib/hls.mjs';
import { wrapKey } from './lib/keywrap.mjs';
import { findSongLinks } from './lib/links.mjs';
import { ffprobeDuration } from './lib/proc.mjs';
import { uploadHls } from './lib/kv.mjs';
import { buildEpisode, loadSiglaConfig, offsetTiming } from './lib/sigla.mjs';
import { prepareStory } from './lib/story.mjs';
import { buildTiming } from './lib/timing.mjs';
import { DIALOGUE_MODEL, dialogueToSpeech } from './lib/dialogue.mjs';
import { textToSpeech } from './lib/tts.mjs';
import { scaleAlignment, speedUp, voiceSpeed } from './lib/voices.mjs';

const args = process.argv.slice(2);
const file = args.find((a) => !a.startsWith('--'));
const dryRun = args.includes('--dry-run');
const replace = args.includes('--replace');
const noSigla = args.includes('--senza-sigla');
const regenVoice = args.includes('--rigenera-voce');

async function main() {
  if (!file) throw new Error('Uso: node pipeline/publish.mjs <story.json> [--dry-run] [--replace]');
  const cfg = loadConfig();
  const story = prepareStory(JSON.parse(readFileSync(resolve(file), 'utf8')));
  const outDir = join(OUTPUT_DIR, story.id);
  mkdirSync(outDir, { recursive: true });
  writeFileSync(join(outDir, 'story.json'), JSON.stringify(story, null, 2));

  console.log(`▶ ${story.id} – «${story.title}»${story.format === 'intervista' ? ' (intervista)' : ''}${dryRun ? ' (prova locale)' : ''}`);
  console.log(`  ${story.wordCount} parole, circa ${(story.wordCount / 150).toFixed(1)} minuti di lettura`);

  // 1. Controlli su D1 prima di spendere crediti
  if (!dryRun) {
    if ((await storyExists(cfg, story.id)) && !replace) {
      throw new Error(`Esiste già un racconto con id ${story.id}. Usa --replace per sostituirlo.`);
    }
  }

  // 2. Link alla canzone originale (solo fonti ufficiali)
  {
    if (!story.links?.apple && !story.links?.youtube) {
      console.log('▶ Link ufficiali');
      const found = await findSongLinks(story.title, story.artist, cfg.youtubeApiKey);
      story.links = { apple: found.apple, youtube: found.youtube, spotify: found.spotify };
    }
    console.log(`  Apple: ${story.links.apple || '—'}\n  YouTube: ${story.links.youtube}\n  Spotify: ${story.links.spotify}`);
  }

  // 3. Voce (riusata se il testo non è cambiato)
  const interview = story.format === 'intervista';
  const voiceKey = interview
    ? `${DIALOGUE_MODEL}|${JSON.stringify(story.dialogue)}`
    : `${cfg.elevenlabs.voiceId}|${cfg.elevenlabs.modelId}|${story.text}`;
  const textHash = createHash('sha256').update(voiceKey).digest('hex');
  const alignPath = join(outDir, 'alignment.json');
  const audioPath = join(outDir, 'narration.mp3');
  let alignment;
  const cached = existsSync(alignPath) && existsSync(audioPath) ? JSON.parse(readFileSync(alignPath, 'utf8')) : null;
  // Stesso testo → si riusa l'audio, anche se nel frattempo è cambiata la voce:
  // così ripubblicare (es. per una sigla nuova) non consuma crediti.
  // (per le interviste conta anche chi dice cosa: si riusa solo se il copione è identico)
  const sameText = cached && (cached.textHash === textHash || (!interview && cached.alignment?.characters?.join('') === story.text));
  // voce con cui è stato fatto l'audio (per la velocità di base in pipeline/voices.json)
  let audioVoice = null;
  if (sameText && !regenVoice) {
    const otherVoice = cached.textHash !== textHash;
    audioVoice = cached.voiceId ?? (otherVoice ? null : cfg.elevenlabs.voiceId);
    console.log(`▶ Voce: riuso l’audio già generato${otherVoice ? ' (fatto con un’altra voce: --rigenera-voce per rifarlo)' : ''}`);
    alignment = cached.alignment;
  } else {
    if (interview) {
      console.log(`▶ Dialogo a più voci (ElevenLabs ${DIALOGUE_MODEL})`);
      const r = await dialogueToSpeech(cfg.elevenlabs, story.dialogue, outDir);
      alignment = r.alignment;
      if (r.cost) console.log(`  crediti usati: ${r.cost}`);
    } else {
      console.log('▶ Voce (ElevenLabs)');
      ({ alignment } = await textToSpeech(cfg.elevenlabs, story.text, outDir));
      audioVoice = cfg.elevenlabs.voiceId;
    }
    writeFileSync(alignPath, JSON.stringify({ textHash, alignment, voiceId: interview ? null : audioVoice }));
  }

  // 3b. Velocità di base della voce (solo racconti: nelle interviste parlano più voci)
  let voicePath = audioPath;
  const speed = interview ? 1 : voiceSpeed(audioVoice);
  if (speed !== 1) {
    voicePath = await speedUp(audioPath, join(outDir, 'narration_speed.mp3'), speed);
    alignment = scaleAlignment(alignment, speed);
    console.log(`▶ Velocità di base della voce: ${speed}× (pipeline/voices.json)`);
  }

  // 4. Timing per parola e frase (riferito alla sola voce)
  const duration = await ffprobeDuration(voicePath);
  let timing = buildTiming(story.text, alignment, duration);
  console.log(`▶ Timing: ${timing.words.length} parole, ${timing.sentences.length} frasi, voce ${(timing.durationMs / 60000).toFixed(2)} min`);

  // 5. Sigla: testa e coda musicale (pipeline/sigla/sigla.json)
  let episodePath = voicePath;
  if (!noSigla) {
    console.log('▶ Sigla');
    const sigla = loadSiglaConfig();
    episodePath = join(outDir, 'episode.wav');
    const ep = await buildEpisode(voicePath, episodePath, sigla);
    timing = offsetTiming(timing, ep.voiceOffsetMs, Math.round(ep.durationSec * 1000));
    console.log(`  musica ${ep.gainDb} dB · voce da ${(ep.voiceOffsetMs / 1000).toFixed(1)} s · totale ${(ep.durationSec / 60).toFixed(2)} min`);
  }
  writeFileSync(join(outDir, 'timing.json'), JSON.stringify(timing));

  // 6. HLS cifrato
  console.log('▶ HLS AES-128');
  const hls = await encodeHls(episodePath, outDir);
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
      title: story.title,
      artist: story.artist,
      artist_id: story.artist_id,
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
      sources_json: JSON.stringify(story.sources),
      format: story.format,
      script_json: interview ? JSON.stringify(story.script) : null,
    },
    { ...wrapped, hlsIv: `0x${hls.iv.toString('hex')}` },
  );
  console.log(`✓ Pubblicato: ${story.id}`);
}

main().catch((e) => {
  console.error(`✗ ${e.message}`);
  process.exit(1);
});
