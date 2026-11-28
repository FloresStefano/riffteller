// Velocità di base per voce (pipeline/voices.json): alcune voci narranti sono
// lente e vengono accelerate prima della sigla, senza cambiare il tono.
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { ROOT } from './config.mjs';
import { run } from './proc.mjs';

export function voiceSpeed(voiceId, file = join(ROOT, 'pipeline', 'voices.json')) {
  try {
    const v = JSON.parse(readFileSync(file, 'utf8')).voices?.[voiceId];
    const s = Number(v?.speed);
    return Number.isFinite(s) && s >= 0.5 && s <= 2 ? s : 1;
  } catch {
    return 1;
  }
}

/** Tempi dell'allineamento riferiti all'audio accelerato. */
export function scaleAlignment(a, speed) {
  if (speed === 1) return a;
  return { characters: a.characters, starts: a.starts.map((t) => t / speed), ends: a.ends.map((t) => t / speed) };
}

/** Accelera l'audio della voce (atempo mantiene il tono). */
export async function speedUp(input, output, speed) {
  await run('ffmpeg', ['-y', '-v', 'error', '-i', input, '-filter:a', `atempo=${speed}`, '-c:a', 'libmp3lame', '-b:a', '128k', output]);
  return output;
}
