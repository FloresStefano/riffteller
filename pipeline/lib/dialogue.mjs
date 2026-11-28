// Interviste a più voci: ElevenLabs text-to-dialogue "with-timestamps" (eleven_v3).
//
// Le battute hanno indicazioni di recitazione tra parentesi quadre in inglese
// (es. "[laughs]", "[interrupting]"): la voce le interpreta e non le legge.
// Il testo mostrato nell'app è quello senza indicazioni, una battuta per
// paragrafo; l'allineamento restituito viene ripulito dalle indicazioni e
// riportato su quel testo.
import { writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { ffprobeDuration, run } from './proc.mjs';

const API = 'https://api.elevenlabs.io/v1/text-to-dialogue/with-timestamps?output_format=mp3_44100_128';
export const DIALOGUE_MODEL = 'eleven_v3';
const MAX_CHUNK = 2500; // caratteri per richiesta, con margine sul limite del modello

const TAG = /\[[^\]]*\]\s*/g;

/** Battuta senza indicazioni di recitazione, spazi normalizzati. */
export function cleanLine(text) {
  return text.replace(TAG, '').replace(/\s+/g, ' ').trim();
}

/**
 * Testo mostrato (una battuta per paragrafo) e posizione di ogni battuta.
 * lines: [{ who, text }] → { text, ranges: [{ who, c0, c1 }] }
 */
export function buildScriptText(lines) {
  let text = '';
  const ranges = [];
  for (const l of lines) {
    if (text) text += '\n\n';
    const c0 = text.length;
    text += cleanLine(l.text);
    ranges.push({ who: l.who, c0, c1: text.length });
  }
  return { text, ranges };
}

/** Gruppi di battute consecutive sotto MAX_CHUNK caratteri. */
export function chunkLines(lines, max = MAX_CHUNK) {
  const chunks = [];
  let cur = [];
  let size = 0;
  for (const l of lines) {
    if (cur.length && size + l.text.length > max) {
      chunks.push(cur);
      cur = [];
      size = 0;
    }
    cur.push(l);
    size += l.text.length;
  }
  if (cur.length) chunks.push(cur);
  return chunks;
}

/**
 * Tempi dei caratteri di una battuta senza le indicazioni: dai caratteri grezzi
 * (con "[...]") tiene solo quelli fuori dalle parentesi.
 */
export function stripTagTimes(raw, starts, ends) {
  const keep = new Array(raw.length).fill(true);
  for (const m of raw.matchAll(TAG)) for (let k = m.index; k < m.index + m[0].length; k++) keep[k] = false;
  const out = { characters: [], starts: [], ends: [] };
  for (let k = 0; k < raw.length; k++) {
    if (!keep[k]) continue;
    out.characters.push(raw[k]);
    out.starts.push(starts[k]);
    out.ends.push(ends[k]);
  }
  return out;
}

async function synthesize(apiKey, inputs) {
  for (let attempt = 1; ; attempt++) {
    const res = await fetch(API, {
      method: 'POST',
      headers: { 'xi-api-key': apiKey, 'content-type': 'application/json' },
      body: JSON.stringify({ model_id: DIALOGUE_MODEL, language_code: 'it', inputs }),
    });
    if (res.ok) return { data: await res.json(), cost: Number(res.headers.get('character-cost')) || null };
    const detail = await res.text();
    if ((res.status === 429 || res.status >= 500) && attempt < 4) {
      await new Promise((r) => setTimeout(r, 2000 * attempt));
      continue;
    }
    throw new Error(`ElevenLabs dialogo ${res.status}: ${detail.slice(0, 500)}`);
  }
}

/**
 * Genera l'intervista. lines: [{ who, text, voice }].
 * Scrive narration.mp3 in outDir e restituisce { audioPath, alignment, cost }
 * con l'allineamento riferito al testo di buildScriptText(lines).
 */
export async function dialogueToSpeech(cfg, lines, outDir) {
  const chunks = chunkLines(lines);
  const parts = [];
  const all = { characters: [], starts: [], ends: [] };
  let offset = 0;
  let cost = 0;
  let first = true;

  for (let i = 0; i < chunks.length; i++) {
    const chunk = chunks[i];
    const chars = chunk.reduce((n, l) => n + l.text.length, 0);
    console.log(`  · dialogo: blocco ${i + 1}/${chunks.length} (${chunk.length} battute, ${chars} caratteri)`);
    const { data, cost: c } = await synthesize(cfg.apiKey, chunk.map((l) => ({ text: l.text, voice_id: l.voice })));
    cost += c ?? 0;

    const partPath = join(outDir, `dialogue_part_${String(i).padStart(2, '0')}.mp3`);
    writeFileSync(partPath, Buffer.from(data.audio_base64, 'base64'));
    parts.push(partPath);

    const a = data.alignment;
    const segs = [...(data.voice_segments || [])].sort((x, y) => x.dialogue_input_index - y.dialogue_input_index);
    chunk.forEach((line, k) => {
      // Caratteri della battuta k: dai voice_segments, altrimenti in sequenza.
      const seg = segs.filter((s) => s.dialogue_input_index === k);
      const c0 = seg.length ? Math.min(...seg.map((s) => s.character_start_index)) : null;
      const c1 = seg.length ? Math.max(...seg.map((s) => s.character_end_index)) : null;
      const raw = c0 == null ? line.text : a.characters.slice(c0, c1).join('');
      const base = c0 ?? 0;
      const st = a.character_start_times_seconds.slice(base, base + raw.length).map((t) => t + offset);
      const en = a.character_end_times_seconds.slice(base, base + raw.length).map((t) => t + offset);
      const clean = stripTagTimes(raw, st, en);
      // Separatore tra battute: "\n\n" con il tempo di fine della battuta precedente.
      if (!first) {
        const t = all.ends.at(-1) ?? offset;
        all.characters.push('\n', '\n');
        all.starts.push(t, t);
        all.ends.push(t, t);
      }
      first = false;
      // Spazi iniziali/finali come nel testo ripulito.
      let s = 0;
      let e = clean.characters.length;
      while (s < e && /\s/.test(clean.characters[s])) s++;
      while (e > s && /\s/.test(clean.characters[e - 1])) e--;
      all.characters.push(...clean.characters.slice(s, e));
      all.starts.push(...clean.starts.slice(s, e));
      all.ends.push(...clean.ends.slice(s, e));
    });
    offset += await ffprobeDuration(partPath);
  }

  const audioPath = join(outDir, 'narration.mp3');
  if (parts.length === 1) {
    await run('ffmpeg', ['-y', '-v', 'error', '-i', parts[0], '-c', 'copy', audioPath]);
  } else {
    const listPath = join(outDir, 'dialogue_parts.txt');
    writeFileSync(listPath, parts.map((p) => `file '${p.replace(/\\/g, '/')}'`).join('\n'));
    await run('ffmpeg', ['-y', '-v', 'error', '-f', 'concat', '-safe', '0', '-i', listPath, '-c', 'copy', audioPath]);
  }
  return { audioPath, alignment: all, cost: cost || null };
}
