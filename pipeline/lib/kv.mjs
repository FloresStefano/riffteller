// Upload di playlist e segmenti HLS cifrati su Workers KV (privato: solo il
// Worker li legge). Usa l'API REST di Cloudflare con CLOUDFLARE_API_TOKEN.
// L'id del namespace viene letto da worker/wrangler.toml (binding AUDIO).
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { ROOT } from '../check-secrets.mjs';

const API = 'https://api.cloudflare.com/client/v4';

export function namespaceId() {
  const toml = readFileSync(join(ROOT, 'worker', 'wrangler.toml'), 'utf8');
  const block = toml.split('[[kv_namespaces]]')[1] || '';
  const binding = block.match(/binding\s*=\s*"([^"]+)"/)?.[1];
  const id = block.match(/\bid\s*=\s*"([0-9a-f]{32})"/)?.[1];
  if (binding !== 'AUDIO' || !id) throw new Error('Namespace KV "AUDIO" non trovato in worker/wrangler.toml');
  return id;
}

async function cf(cfg, path, init = {}) {
  const res = await fetch(`${API}/accounts/${cfg.cloudflare.accountId}/storage/kv/namespaces/${namespaceId()}${path}`, {
    ...init,
    headers: { authorization: `Bearer ${cfg.cloudflare.apiToken}`, 'content-type': 'application/json' },
  });
  const body = await res.json().catch(() => ({}));
  if (!res.ok || body.success === false) {
    const msg = (body.errors || []).map((e) => `${e.code}: ${e.message}`).join('; ') || res.statusText;
    throw new Error(`Workers KV ${res.status}: ${msg}`);
  }
  return body;
}

async function listKeys(cfg, prefix) {
  const keys = [];
  let cursor = '';
  do {
    const q = new URLSearchParams({ prefix, limit: '1000', ...(cursor ? { cursor } : {}) });
    const body = await cf(cfg, `/keys?${q}`);
    keys.push(...body.result.map((k) => k.name));
    cursor = body.result_info?.cursor || '';
  } while (cursor);
  return keys;
}

/** Carica index.m3u8 e i segmenti sotto `prefix/` e rimuove eventuali segmenti vecchi rimasti. */
export async function uploadHls(cfg, prefix, hls) {
  const files = ['index.m3u8', ...hls.segments];
  const pairs = files.map((name) => ({
    key: `${prefix}/${name}`,
    value: readFileSync(join(hls.dir, name)).toString('base64'),
    base64: true,
  }));
  // Una richiesta bulk accetta fino a 10.000 chiavi e 100 MB: un racconto ci sta largamente.
  await cf(cfg, '/bulk', { method: 'PUT', body: JSON.stringify(pairs) });
  console.log(`  · KV: ${files.length} file caricati`);

  const wanted = new Set(pairs.map((p) => p.key));
  const stale = (await listKeys(cfg, `${prefix}/`)).filter((k) => !wanted.has(k));
  if (stale.length) {
    await cf(cfg, '/bulk/delete', { method: 'POST', body: JSON.stringify(stale) });
    console.log(`  · KV: ${stale.length} segmenti vecchi rimossi`);
  }
}
