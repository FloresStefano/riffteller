import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { ffprobeDuration, run } from '../lib/proc.mjs';
import { buildEpisode, loadSiglaConfig, offsetTiming, siglaPlan } from '../lib/sigla.mjs';

const CFG = {
  file: 'sigla.mp3',
  intro: { start: 0, full: 10, fadeOut: 4, silenceAfter: 2 },
  outro: { silenceBefore: 2, start: 'continua', fadeIn: 4, full: 10, fadeOut: 6 },
  musicBelowVoiceDb: 2,
  gainDb: null,
};

/** Volume medio (dB) di un tratto di file. */
function meanDb(path, from, length) {
  return new Promise((resolve) => {
    const p = spawn('ffmpeg', ['-hide_banner', '-nostats', '-ss', String(from), '-t', String(length), '-i', path, '-af', 'volumedetect', '-f', 'null', '-']);
    let err = '';
    p.stderr.on('data', (d) => (err += d));
    p.on('close', () => resolve(parseFloat(err.match(/mean_volume:\s*(-?[\d.]+)/)?.[1] ?? '-999')));
  });
}

test('sigla: la coda riparte da dove si era fermata la testa', () => {
  const p = siglaPlan(CFG);
  assert.equal(p.intro.length, 14);
  assert.equal(p.voiceOffset, 16); // 10 pieni + 4 di sfumatura + 2 di silenzio
  assert.equal(p.outro.from, 14);
  assert.equal(p.outro.length, 20); // 4 di salita + 10 pieni + 6 di sfumatura
  assert.equal(p.musicNeeded, 34);
});

test('sigla: il timing del testo si sposta della durata della testa', () => {
  const t = offsetTiming({ durationMs: 1000, words: [{ c0: 0, c1: 3, s: 0, e: 400 }], sentences: [{ c0: 0, c1: 3, s: 0, e: 400, w0: 0, w1: 0 }] }, 16000, 37000);
  assert.deepEqual([t.words[0].s, t.words[0].e, t.sentences[0].s], [16000, 16400, 16000]);
  assert.equal(t.durationMs, 37000);
  assert.equal(t.voiceOffsetMs, 16000);
});

test('sigla: manca il file → errore chiaro', () => {
  const dir = mkdtempSync(join(tmpdir(), 'riff-sigla-'));
  try {
    writeFileSync(join(dir, 'sigla.json'), JSON.stringify(CFG));
    assert.throws(() => loadSiglaConfig(dir), /Sigla mancante/);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

test('sigla: episodio = testa + silenzio + voce + silenzio + coda, volume adattato', async () => {
  const dir = mkdtempSync(join(tmpdir(), 'riff-sigla-'));
  try {
    // "musica" forte (440 Hz) da 60 s e "voce" più bassa (220 Hz) da 10 s
    const music = join(dir, 'sigla.mp3');
    const voice = join(dir, 'voce.mp3');
    await run('ffmpeg', ['-y', '-v', 'error', '-f', 'lavfi', '-i', 'sine=frequency=440:duration=60', '-af', 'volume=0.9', '-ac', '2', music]);
    await run('ffmpeg', ['-y', '-v', 'error', '-f', 'lavfi', '-i', 'sine=frequency=220:duration=10', '-af', 'volume=0.15', voice]);
    writeFileSync(join(dir, 'sigla.json'), JSON.stringify(CFG));
    const cfg = loadSiglaConfig(dir);
    const out = join(dir, 'episodio.wav');
    const ep = await buildEpisode(voice, out, cfg);

    assert.equal(ep.voiceOffsetMs, 16000);
    assert.ok(Math.abs(ep.durationSec - (14 + 2 + 10 + 2 + 20)) < 0.3, `durata ${ep.durationSec}`);
    assert.ok(Math.abs((await ffprobeDuration(out)) - ep.durationSec) < 0.01);
    assert.ok(ep.gainDb < 0, 'la musica, più forte della voce, viene abbassata');

    const introFull = await meanDb(out, 1, 8);
    const gapBefore = await meanDb(out, 14.3, 1.4);
    const voiceDb = await meanDb(out, 17, 8);
    const gapAfter = await meanDb(out, 26.3, 1.4);
    const outroFull = await meanDb(out, 33, 8);
    const end = await meanDb(out, ep.durationSec - 0.3, 0.3);

    assert.ok(gapBefore < -60 && gapAfter < -60, `silenzi: ${gapBefore} / ${gapAfter} dB`);
    assert.ok(Math.abs(introFull - (voiceDb - 2)) < 1.5, `musica ${introFull} dB, voce ${voiceDb} dB`);
    assert.ok(Math.abs(outroFull - introFull) < 1, `coda ${outroFull} dB, testa ${introFull} dB`);
    assert.ok(end < introFull - 20, `la coda sfuma a zero (${end} dB)`);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});
