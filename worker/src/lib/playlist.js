// Riscrive la playlist HLS salvata in Workers KV: chiave e segmenti diventano URL
// assoluti firmati e a scadenza.
import { signedPath } from './security.js';

export const KEY_URI_PLACEHOLDER = 'riffteller-key';

/** keyUrl: URL già firmato della chiave. I segmenti vengono firmati qui. */
export async function rewritePlaylist(m3u8, { origin, id, secret, ttl, keyUrl, now = Date.now() }) {
  const out = [];
  for (const line of m3u8.split(/\r?\n/)) {
    if (line.startsWith('#EXT-X-KEY:')) {
      if (!line.includes(`URI="${KEY_URI_PLACEHOLDER}"`)) throw new Error('Playlist senza segnaposto della chiave');
      out.push(line.replace(`URI="${KEY_URI_PLACEHOLDER}"`, `URI="${keyUrl}"`));
    } else if (line && !line.startsWith('#')) {
      if (!/^seg_\d{3,}\.ts$/.test(line)) throw new Error(`Segmento inatteso nella playlist: ${line}`);
      out.push(origin + (await signedPath(secret, `/seg/${id}/${line}`, ttl, now)));
    } else {
      out.push(line);
    }
  }
  return out.join('\n');
}
