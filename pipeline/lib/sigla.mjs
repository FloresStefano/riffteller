// Sigla: testa e coda musicale attorno alla voce narrante.
//
//   [musica piena][sfuma a 0][silenzio]  VOCE  [silenzio][sale da 0][musica piena][sfuma a 0]
//
// La coda riparte dal punto del brano in cui la testa si era fermata
// ("start": "continua"). Tempi e file in pipeline/sigla/sigla.json.
import { spawn } from 'node:child_process';
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { ROOT } from '../check-secrets.mjs';
import { ffprobeDuration, run } from './proc.mjs';

export const SIGLA_DIR = join(ROOT, 'pipeline', 'sigla');

export function loadSiglaConfig(dir = SIGLA_DIR) {
  const cfg = JSON.parse(readFileSync(join(dir, 'sigla.json'), 'utf8'));
  const file = join(dir, cfg.file);
  if (!existsSync(file)) {
    throw new Error(`Sigla mancante: ${file}. Copia lì il brano (vedi pipeline/sigla/sigla.json) oppure usa --senza-sigla.`);
  }
  return { ...cfg, path: file };
}

/** Posizioni nel brano e durate risultanti, in secondi. */
export function siglaPlan(cfg) {
  const i = cfg.intro;
  const o = cfg.outro;
  const introMusic = i.full + i.fadeOut;
  const outroStart = o.start === 'continua' ? i.start + introMusic : Number(o.start);
  const outroMusic = o.fadeIn + o.full + o.fadeOut;
  return {
    intro: { from: i.start, length: introMusic, fadeOutAt: i.full, fadeOut: i.fadeOut, silenceAfter: i.silenceAfter },
    outro: { from: outroStart, length: outroMusic, fadeIn: o.fadeIn, fadeOutAt: o.fadeIn + o.full, fadeOut: o.fadeOut, silenceBefore: o.silenceBefore },
    /** ritardo della voce rispetto all'inizio dell'episodio */
    voiceOffset: introMusic + i.silenceAfter,
    musicNeeded: Math.max(i.start + introMusic, outroStart + outroMusic),
  };
}

// Formato comune di tutti i pezzi dell'episodio (la voce mono diventa stereo).
const FMT = 'aresample=44100,aformat=sample_fmts=fltp:channel_layouts=stereo';

/** Volume medio in dB, misurato nello stesso formato in cui il pezzo finirà nell'episodio. */
async function meanVolume(path, { from = 0, length } = {}) {
  const args = ['-hide_banner', '-nostats', '-ss', String(from)];
  if (length) args.push('-t', String(length));
  args.push('-i', path, '-af', `${FMT},volumedetect`, '-f', 'null', '-');
  // volumedetect scrive il risultato su stderr
  return new Promise((resolve, reject) => {
    const p = spawn('ffmpeg', args, { windowsHide: true });
    let err = '';
    p.stderr.on('data', (d) => (err += d));
    p.on('error', reject);
    p.on('close', () => {
      const m = err.match(/mean_volume:\s*(-?[\d.]+) dB/);
      m ? resolve(parseFloat(m[1])) : reject(new Error(`volume non misurabile per ${path}`));
    });
  });
}

/**
 * Crea l'episodio completo (sigla + voce + sigla) in `outPath` (WAV).
 * Restituisce { voiceOffsetMs, durationSec, gainDb }.
 */
export async function buildEpisode(narrationPath, outPath, cfg) {
  const plan = siglaPlan(cfg);
  const musicDuration = await ffprobeDuration(cfg.path);
  if (musicDuration < plan.musicNeeded) {
    throw new Error(`La sigla dura ${musicDuration.toFixed(1)} s ma ne servono almeno ${plan.musicNeeded} s.`);
  }

  let gainDb = cfg.gainDb;
  if (gainDb == null) {
    const voice = await meanVolume(narrationPath);
    const music = await meanVolume(cfg.path, { from: plan.intro.from, length: plan.musicNeeded - plan.intro.from });
    gainDb = Math.round((voice - (cfg.musicBelowVoiceDb ?? 2) - music) * 10) / 10;
  }

  const fmt = FMT;
  const { intro: a, outro: b } = plan;
  const filter = [
    `[0:a]atrim=start=${a.from}:duration=${a.length},asetpts=PTS-STARTPTS,volume=${gainDb}dB,` +
      `afade=t=out:st=${a.fadeOutAt}:d=${a.fadeOut},${fmt},apad=pad_dur=${a.silenceAfter}[intro]`,
    `[1:a]${fmt}[voice]`,
    `[0:a]atrim=start=${b.from}:duration=${b.length},asetpts=PTS-STARTPTS,volume=${gainDb}dB,` +
      `afade=t=in:st=0:d=${b.fadeIn},afade=t=out:st=${b.fadeOutAt}:d=${b.fadeOut}:curve=qsin,${fmt},` +
      `adelay=${Math.round(b.silenceBefore * 1000)}:all=1[outro]`,
    `[intro][voice][outro]concat=n=3:v=0:a=1[out]`,
  ].join(';');

  await run('ffmpeg', ['-y', '-v', 'error', '-i', cfg.path, '-i', narrationPath, '-filter_complex', filter, '-map', '[out]', '-c:a', 'pcm_s16le', outPath]);
  return { voiceOffsetMs: Math.round(plan.voiceOffset * 1000), durationSec: await ffprobeDuration(outPath), gainDb };
}

/** Sposta i tempi del testo sincronizzato per tenere conto della sigla iniziale. */
export function offsetTiming(timing, offsetMs, totalDurationMs) {
  const shift = (x) => ({ ...x, s: x.s + offsetMs, e: x.e + offsetMs });
  return { ...timing, durationMs: totalDurationMs, voiceOffsetMs: offsetMs, words: timing.words.map(shift), sentences: timing.sentences.map(shift) };
}
