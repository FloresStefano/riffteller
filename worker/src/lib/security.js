// Firma HMAC degli URL, verifica del token app, CORS e cifratura delle chiavi.
// Solo WebCrypto: gira sia nel Worker sia in Node (test).

const enc = new TextEncoder();
const hmacKeys = new Map();

function b64url(bytes) {
  let s = '';
  for (const b of new Uint8Array(bytes)) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function b64decode(s) {
  const bin = atob(s);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

/** Confronto a tempo costante tra stringhe. */
export function safeEqual(a, b) {
  if (typeof a !== 'string' || typeof b !== 'string') return false;
  const x = enc.encode(a);
  const y = enc.encode(b);
  let diff = x.length ^ y.length;
  for (let i = 0; i < Math.max(x.length, y.length); i++) diff |= (x[i] ?? 0) ^ (y[i] ?? 0);
  return diff === 0;
}

async function hmacKey(secret) {
  if (!hmacKeys.has(secret)) {
    hmacKeys.set(
      secret,
      crypto.subtle.importKey('raw', enc.encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']),
    );
  }
  return hmacKeys.get(secret);
}

export async function sign(secret, path, exp) {
  const mac = await crypto.subtle.sign('HMAC', await hmacKey(secret), enc.encode(`${path}|${exp}`));
  return b64url(mac);
}

/** Restituisce `${path}?exp=…&sig=…`, valido `ttl` secondi. */
export async function signedPath(secret, path, ttl, now = Date.now()) {
  const exp = Math.floor(now / 1000) + ttl;
  return `${path}?exp=${exp}&sig=${await sign(secret, path, exp)}`;
}

/** Verifica firma e scadenza dell'URL richiesto. */
export async function verifySigned(secret, url, now = Date.now()) {
  const exp = Number(url.searchParams.get('exp'));
  const sig = url.searchParams.get('sig') || '';
  if (!Number.isInteger(exp) || exp < Math.floor(now / 1000)) return false;
  return safeEqual(sig, await sign(secret, url.pathname, exp));
}

export function appTokenOk(request, env) {
  const t = request.headers.get('x-app-token') || '';
  return Boolean(env.APP_TOKEN) && safeEqual(t, env.APP_TOKEN);
}

/** Decifra la chiave AES-128 del racconto (AES-256-GCM con KEY_ENCRYPTION_KEY). */
export async function unwrapKey(kekB64, keyEncB64, keyIvB64) {
  const kek = await crypto.subtle.importKey('raw', b64decode(kekB64), 'AES-GCM', false, ['decrypt']);
  const key = await crypto.subtle.decrypt({ name: 'AES-GCM', iv: b64decode(keyIvB64) }, kek, b64decode(keyEncB64));
  return new Uint8Array(key);
}

const LOCALHOST = /^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/;

export function allowedOrigin(request, env) {
  const origin = request.headers.get('origin');
  if (!origin) return null;
  const list = (env.ALLOWED_ORIGINS || '').split(',').map((s) => s.trim()).filter(Boolean);
  if (list.includes(origin)) return origin;
  if (env.ALLOW_LOCALHOST === 'true' && LOCALHOST.test(origin)) return origin;
  return null;
}

export function corsHeaders(origin) {
  if (!origin) return {};
  return {
    'access-control-allow-origin': origin,
    'access-control-allow-methods': 'GET, OPTIONS',
    'access-control-allow-headers': 'x-app-token, range',
    'access-control-max-age': '600',
    vary: 'Origin',
  };
}
