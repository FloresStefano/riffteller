// ElevenLabs text-to-speech "with-timestamps": audio MP3 + allineamento per carattere.
// I testi lunghi vengono divisi per paragrafi, sintetizzati a pezzi (con
// previous_text/next_text per mantenere l'intonazione) e poi ricomposti.
import { writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { ffprobeDuration, run } from './proc.mjs';

const API = 'https://api.elevenlabs.io/v1/text-to-speech';
const MAX_CHUNK = 4500; // margine ampio sotto il limite per richiesta

/** Divide il testo in blocchi di paragrafi interi. Restituisce [{start, end}] (indici nel testo). */
export function splitChunks(text, max = MAX_CHUNK) {
  const paras = [];
  const re = /\n\s*\n/g;
  let last = 0;
  let m;
  while ((m = re.exec(text))) {
    paras.push({ start: last, end: m.index + m[0].length });
    last = m.index + m[0].length;
  }
  if (last < text.length) paras.push({ start: last, end: text.length });

  const chunks = [];
  for (const p of paras) {
    const cur = chunks.at(-1);
    if (cur && p.end - cur.start <= max) cur.end = p.end;
    else chunks.push({ ...p });
  }
  // Un singolo paragrafo troppo lungo viene spezzato sulle frasi.
  return chunks.flatMap((c) => (c.end - c.start <= max ? [c] : splitBySentence(text, c, max)));
}

function splitBySentence(text, { start, end }, max) {
  const out = [];
  let s = start;
  while (end - s > max) {
    const slice = text.slice(s, s + max);
    const cut = Math.max(slice.lastIndexOf('. '), slice.lastIndexOf('! '), slice.lastIndexOf('? '));
    const e = cut > 0 ? s + cut + 2 : s + max;
    out.push({ start: s, end: e });
    s = e;
  }
  out.push({ start: s, end });
  return out;
}

async function synthesize(cfg, text, previousText, nextText) {
  const url = `${API}/${encodeURIComponent(cfg.voiceId)}/with-timestamps?output_format=mp3_44100_128`;
  const body = { text, model_id: cfg.modelId };
  if (previousText) body.previous_text = previousText;
  if (nextText) body.next_text = nextText;
  for (let attempt = 1; ; attempt++) {
    const res = await fetch(url, {
      method: 'POST',
      headers: { 'xi-api-key': cfg.apiKey, 'content-type': 'application/json' },
      body: JSON.stringify(body),
    });
    if (res.ok) return res.json();
    const detail = await res.text();
    if ((res.status === 429 || res.status >= 500) && attempt < 4) {
      await new Promise((r) => setTimeout(r, 2000 * attempt));
      continue;
    }
    throw new Error(`ElevenLabs ${res.status}: ${detail.slice(0, 500)}`);
  }
}

/**
 * Sintetizza il testo. Scrive narration.mp3 in outDir e restituisce
 * { audioPath, alignment: { characters, starts, ends } } con i tempi in secondi
 * riferiti all'audio completo e i caratteri allineati al testo originale.
 */
export async function textToSpeech(cfg, text, outDir) {
  const chunks = splitChunks(text);
  const parts = [];
  const characters = [];
  const starts = [];
  const ends = [];
  let offset = 0;

  for (let i = 0; i < chunks.length; i++) {
    const { start, end } = chunks[i];
    const chunkText = text.slice(start, end);
    const prev = i > 0 ? text.slice(Math.max(0, start - 1000), start) : '';
    const next = i < chunks.length - 1 ? text.slice(end, end + 1000) : '';
    console.log(`  · voce: blocco ${i + 1}/${chunks.length} (${chunkText.length} caratteri)`);
    const data = await synthesize(cfg, chunkText, prev, next);

    const partPath = join(outDir, `tts_part_${String(i).padStart(2, '0')}.mp3`);
    writeFileSync(partPath, Buffer.from(data.audio_base64, 'base64'));
    parts.push(partPath);

    const a = data.alignment;
    for (let k = 0; k < a.characters.length; k++) {
      characters.push(a.characters[k]);
      starts.push(a.character_start_times_seconds[k] + offset);
      ends.push(a.character_end_times_seconds[k] + offset);
    }
    offset += await ffprobeDuration(partPath);
  }

  const audioPath = join(outDir, 'narration.mp3');
  if (parts.length === 1) {
    await run('ffmpeg', ['-y', '-v', 'error', '-i', parts[0], '-c', 'copy', audioPath]);
  } else {
    const listPath = join(outDir, 'tts_parts.txt');
    writeFileSync(listPath, parts.map((p) => `file '${p.replace(/\\/g, '/')}'`).join('\n'));
    await run('ffmpeg', ['-y', '-v', 'error', '-f', 'concat', '-safe', '0', '-i', listPath, '-c', 'copy', audioPath]);
  }
  return { audioPath, alignment: { characters, starts, ends } };
}
