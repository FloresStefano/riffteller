import assert from 'node:assert/strict';
import { createCipheriv, randomBytes } from 'node:crypto';
import { test } from 'node:test';
import { rewritePlaylist } from '../src/lib/playlist.js';
import { ftsQuery } from '../src/lib/queries.js';
import { allowedOrigin, safeEqual, signedPath, unwrapKey, verifySigned } from '../src/lib/security.js';

const SECRET = 'test-secret';

test('URL firmati: validi fino alla scadenza, non alterabili', async () => {
  const now = Date.now();
  const p = await signedPath(SECRET, '/seg/fs-x/seg_000.ts', 300, now);
  const u = new URL(`https://api.test${p}`);
  assert.equal(await verifySigned(SECRET, u, now), true);
  assert.equal(await verifySigned(SECRET, u, now + 301_000), false, 'scaduto');
  assert.equal(await verifySigned('altro', u, now), false, 'segreto diverso');
  const other = new URL(u);
  other.pathname = '/seg/fs-x/seg_001.ts';
  assert.equal(await verifySigned(SECRET, other, now), false, 'path diverso');
  const later = new URL(u);
  later.searchParams.set('exp', String(Number(u.searchParams.get('exp')) + 3600));
  assert.equal(await verifySigned(SECRET, later, now), false, 'scadenza allungata');
});

test('playlist: chiave e segmenti riscritti con URL firmati', async () => {
  const m3u8 = [
    '#EXTM3U', '#EXT-X-VERSION:3', '#EXT-X-TARGETDURATION:10', '#EXT-X-PLAYLIST-TYPE:VOD',
    '#EXT-X-KEY:METHOD=AES-128,URI="riffteller-key",IV=0x00112233445566778899aabbccddeeff',
    '#EXTINF:10.0,', 'seg_000.ts', '#EXTINF:5.0,', 'seg_001.ts', '#EXT-X-ENDLIST',
  ].join('\n');
  const out = await rewritePlaylist(m3u8, { origin: 'https://api.test', id: 'fs-x', secret: SECRET, ttl: 300, keyUrl: 'https://api.test/key/fs-x?exp=1&sig=abc' });
  assert.match(out, /URI="https:\/\/api\.test\/key\/fs-x\?exp=1&sig=abc",IV=0x0011/);
  const segs = out.split('\n').filter((l) => l.startsWith('https://'));
  assert.equal(segs.length, 2);
  for (const s of segs) assert.equal(await verifySigned(SECRET, new URL(s)), true);
  await assert.rejects(rewritePlaylist('#EXTM3U\n../../segreto.ts', { origin: 'o', id: 'x', secret: SECRET, ttl: 1, keyUrl: 'k' }));
});

test('unwrapKey: compatibile con la cifratura della pipeline', async () => {
  // Stesso formato di pipeline/lib/keywrap.mjs
  const kek = randomBytes(32);
  const key = randomBytes(16);
  const iv = randomBytes(12);
  const c = createCipheriv('aes-256-gcm', kek, iv);
  const enc = Buffer.concat([c.update(key), c.final(), c.getAuthTag()]);
  const out = await unwrapKey(kek.toString('base64'), enc.toString('base64'), iv.toString('base64'));
  assert.deepEqual(Buffer.from(out), key);
});

test('CORS: solo le origini ammesse', () => {
  const env = { ALLOWED_ORIGINS: 'https://riffteller.pages.dev' };
  const req = (o) => new Request('https://api.test/stories', { headers: o ? { origin: o } : {} });
  assert.equal(allowedOrigin(req('https://riffteller.pages.dev'), env), 'https://riffteller.pages.dev');
  assert.equal(allowedOrigin(req('https://evil.example'), env), null);
  assert.equal(allowedOrigin(req('http://localhost:5000'), env), null);
  assert.equal(allowedOrigin(req('http://localhost:5000'), { ...env, ALLOW_LOCALHOST: 'true' }), 'http://localhost:5000');
  assert.equal(allowedOrigin(req(null), env), null);
});

test('ricerca: query FTS5 senza operatori iniettabili', () => {
  assert.equal(ftsQuery('Bohemian rhap'), '"Bohemian"* "rhap"*');
  assert.equal(ftsQuery('a" OR 1=1 --'), '"a"* "OR"* "1"* "1"*');
  assert.equal(ftsQuery('  '), null);
  assert.equal(safeEqual('abc', 'abc'), true);
  assert.equal(safeEqual('abc', 'abd'), false);
});
