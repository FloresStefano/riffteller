// ffmpeg: HLS con segmenti AAC mono 48 kbps da ~10 s, cifrati AES-128.
// L'URI della chiave nella playlist è un segnaposto: il Worker lo sostituisce
// con /key/:id firmato, e sostituisce i nomi dei segmenti con URL firmati.
import { randomBytes } from 'node:crypto';
import { mkdirSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { run } from './proc.mjs';

export const KEY_URI_PLACEHOLDER = 'riffteller-key';

/** Restituisce { dir, playlist, segments, key, iv } (key/iv: Buffer da 16 byte). */
export async function encodeHls(inputPath, outDir, { key = randomBytes(16), iv = randomBytes(16) } = {}) {
  const dir = join(outDir, 'hls');
  rmSync(dir, { recursive: true, force: true });
  mkdirSync(dir, { recursive: true });

  // Chiave e keyinfo esistono solo durante la codifica.
  const keyPath = join(outDir, '.hls.key');
  const keyInfoPath = join(outDir, '.hls.keyinfo');
  writeFileSync(keyPath, key);
  writeFileSync(keyInfoPath, `${KEY_URI_PLACEHOLDER}\n${keyPath.replace(/\\/g, '/')}\n${iv.toString('hex')}\n`);

  try {
    await run('ffmpeg', [
      '-y', '-v', 'error',
      '-i', inputPath,
      '-vn', '-ac', '1', '-ar', '44100',
      '-c:a', 'aac', '-b:a', '48k',
      '-f', 'hls',
      '-hls_time', '10',
      '-hls_playlist_type', 'vod',
      '-hls_segment_type', 'mpegts',
      '-hls_key_info_file', keyInfoPath,
      '-hls_segment_filename', join(dir, 'seg_%03d.ts').replace(/\\/g, '/'),
      join(dir, 'index.m3u8').replace(/\\/g, '/'),
    ]);
  } finally {
    rmSync(keyPath, { force: true });
    rmSync(keyInfoPath, { force: true });
  }

  const playlist = readFileSync(join(dir, 'index.m3u8'), 'utf8');
  if (!playlist.includes(`METHOD=AES-128,URI="${KEY_URI_PLACEHOLDER}"`)) {
    throw new Error('La playlist HLS non risulta cifrata: controlla la versione di ffmpeg.');
  }
  const segments = readdirSync(dir).filter((f) => f.endsWith('.ts')).sort();
  return { dir, playlist, segments, key, iv };
}
