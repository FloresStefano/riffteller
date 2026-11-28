import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { encodeHls, KEY_URI_PLACEHOLDER } from '../lib/hls.mjs';
import { unwrapKey, wrapKey } from '../lib/keywrap.mjs';
import { normalize, pickItunesTrack, searchLinks } from '../lib/links.mjs';
import { ffprobeDuration, run } from '../lib/proc.mjs';
import { prepareStory, slug } from '../lib/story.mjs';
import { buildTiming, mapAlignment } from '../lib/timing.mjs';
import { splitChunks } from '../lib/tts.mjs';

// Allineamento finto: 50 ms per carattere.
function fakeAlignment(text) {
  const characters = [...text];
  return {
    characters,
    starts: characters.map((_, i) => i * 0.05),
    ends: characters.map((_, i) => (i + 1) * 0.05),
  };
}

test('timing: parole e frasi coprono il testo con tempi crescenti', () => {
  const text = 'Era il 1975. I Queen entrano in studio!\n\nNasce così una leggenda… E poi?';
  const t = buildTiming(text, fakeAlignment(text));
  assert.equal(t.words.length, text.split(/\s+/).length);
  assert.deepEqual(
    t.sentences.map((s) => text.slice(s.c0, s.c1)),
    ['Era il 1975.', 'I Queen entrano in studio!', 'Nasce così una leggenda…', 'E poi?'],
  );
  for (let i = 1; i < t.words.length; i++) assert.ok(t.words[i].s >= t.words[i - 1].s);
  assert.equal(t.words[0].s, 0);
  assert.equal(t.sentences.at(-1).w1, t.words.length - 1);
});

test('timing: caratteri normalizzati dal servizio vengono interpolati', () => {
  const text = 'L’album «Nevermind» esce.';
  const a = fakeAlignment(text.replace('’', "'").replace('«', '"').replace('»', '"'));
  const { starts } = mapAlignment(text, a);
  assert.ok(starts.every((x) => typeof x === 'number' && Number.isFinite(x)));
  for (let i = 1; i < starts.length; i++) assert.ok(starts[i] >= starts[i - 1]);
});

test('tts: i blocchi sono paragrafi interi e ricompongono il testo', () => {
  const para = 'Frase di prova. '.repeat(40).trim();
  const text = Array(10).fill(para).join('\n\n');
  const chunks = splitChunks(text, 1500);
  assert.ok(chunks.length > 1);
  assert.equal(chunks.map((c) => text.slice(c.start, c.end)).join(''), text);
  assert.ok(chunks.every((c) => c.end - c.start <= 1500));
});

test('keywrap: la chiave cifrata con la KEK torna identica', () => {
  const kek = randomBytes(32).toString('base64');
  const key = randomBytes(16);
  const w = wrapKey(key, kek);
  assert.deepEqual(unwrapKey(w.keyEnc, w.keyIv, kek), key);
  assert.throws(() => unwrapKey(w.keyEnc, w.keyIv, randomBytes(32).toString('base64')));
  assert.throws(() => wrapKey(key, 'INSERISCI_QUI'), /32 byte/);
});

test('story: id, date e validazione', () => {
  const src = [{ title: 'Wikipedia', url: 'https://it.wikipedia.org/wiki/Bohemian_Rhapsody' }];
  const fs = prepareStory({ title: 'Bohemian Rhapsody', artist: 'Queen', year: 1975, text: 'Ciao.', date: '2026-11-27', tags: ['Rock', ' anni 70 '], sources: src });
  assert.equal(fs.id, 'fs-bohemian-rhapsody-queen');
  assert.equal(fs.type, 'famous_song');
  assert.deepEqual(fs.tags, ['rock', 'anni 70']);
  assert.throws(() => prepareStory({ type: 'accadde_oggi', title: 'x', artist: 'y', year: 1970, text: 'z', tags: ['rock'] }), /famous_song/);
  assert.throws(() => prepareStory({ title: 'x', artist: 'y', text: 'z', tags: ['rock'] }), /year/);
  assert.throws(() => prepareStory({ title: 'x', artist: 'y', year: 1970, text: 'z', sources: src }), /genere/);
  assert.throws(() => prepareStory({ title: 'x', artist: 'y', year: 1970, text: 'z', tags: ['rock'] }), /sources/);
  assert.throws(() => prepareStory({ title: 'x', artist: 'y', year: 1970, text: 'z', tags: ['rock'], sources: [{ title: 't', url: 'http://x' }] }), /https/);
  assert.deepEqual(fs.sources, src);
  assert.equal(slug('Sgt. Pepper’s Lonely Hearts Club Band'), 'sgt-pepper-s-lonely-hearts-club-band');
});

test('links: sceglie la traccia originale ed evita karaoke/cover', () => {
  const results = [
    { kind: 'song', trackName: 'Bohemian Rhapsody (Karaoke Version)', artistName: 'Queen', collectionName: 'Karaoke Hits', trackViewUrl: 'k', releaseDate: '2010-01-01' },
    { kind: 'song', trackName: 'Bohemian Rhapsody', artistName: 'Queen Tribute Band', collectionName: 'Tribute', trackViewUrl: 't', releaseDate: '2012-01-01' },
    { kind: 'song', trackName: 'Bohemian Rhapsody (Remastered 2011)', artistName: 'Queen', collectionName: 'A Night At The Opera', trackViewUrl: 'ok', releaseDate: '1975-10-31' },
    { kind: 'song', trackName: 'Bohemian Rhapsody', artistName: 'Queen', collectionName: 'Greatest Hits', trackViewUrl: 'gh', releaseDate: '1981-10-26' },
  ];
  assert.equal(pickItunesTrack(results, 'Bohemian Rhapsody', 'Queen').trackViewUrl, 'ok');
  assert.equal(normalize('Bohemian Rhapsody - 2011 Remaster'), 'bohemian rhapsody');
  assert.match(searchLinks('Let It Be', 'The Beatles').spotify, /^https:\/\/open\.spotify\.com\/search\/Let%20It%20Be%20The%20Beatles$/);
});

test('kv: id del namespace AUDIO letto da wrangler.toml', async () => {
  const { namespaceId } = await import('../lib/kv.mjs');
  assert.match(namespaceId(), /^[0-9a-f]{32}$/);
});

test('hls: segmenti AAC mono cifrati AES-128 e decifrabili con la chiave', async () => {
  const dir = mkdtempSync(join(tmpdir(), 'riff-hls-'));
  try {
    const src = join(dir, 'tone.mp3');
    await run('ffmpeg', ['-y', '-v', 'error', '-f', 'lavfi', '-i', 'sine=frequency=440:duration=25', '-ac', '2', src]);
    const hls = await encodeHls(src, dir);

    assert.equal(hls.segments.length, 3); // 25 s → 10 + 10 + 5
    assert.match(hls.playlist, new RegExp(`#EXT-X-KEY:METHOD=AES-128,URI="${KEY_URI_PLACEHOLDER}",IV=0x${hls.iv.toString('hex')}`, 'i'));
    assert.match(hls.playlist, /#EXT-X-ENDLIST/);

    // Il segmento non è un MPEG-TS in chiaro (sync byte 0x47 ogni 188 byte).
    const seg = readFileSync(join(hls.dir, hls.segments[0]));
    assert.ok(!(seg[0] === 0x47 && seg[188] === 0x47), 'il segmento sembra in chiaro');

    // Con la chiave giusta ffmpeg lo decodifica: AAC, mono, ~48 kbps.
    writeFileSync(join(hls.dir, 'k.key'), hls.key);
    writeFileSync(join(hls.dir, 'local.m3u8'), hls.playlist.replace(KEY_URI_PLACEHOLDER, 'k.key'));
    const out = join(dir, 'decoded.wav');
    await run('ffmpeg', ['-y', '-v', 'error', '-allowed_extensions', 'ALL', '-i', join(hls.dir, 'local.m3u8'), out]);
    const d = await ffprobeDuration(out);
    assert.ok(Math.abs(d - 25) < 0.5, `durata decodificata ${d}`);
    const info = await run('ffprobe', ['-v', 'error', '-select_streams', 'a:0', '-show_entries', 'stream=codec_name,channels', '-of', 'csv=p=0', join(hls.dir, hls.segments[1])]).catch((e) => e.message);
    assert.doesNotMatch(String(info), /^aac,1/m, 'senza chiave il segmento non dovrebbe essere leggibile come AAC');
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

test('artist: validazione della carta d’identità', async () => {
  const { prepareArtist } = await import('../lib/artist.mjs');
  const a = prepareArtist({
    name: 'Deep Purple', kind: 'band', formedYear: 1968, genres: ['Hard Rock'],
    members: [{ name: 'Ian Gillan', role: 'voce', from: 1969, period: '1969–1973, dal 1992' }],
    events: [{ year: 1972, kind: 'album', title: 'Esce Machine Head' }],
  });
  assert.equal(a.id, 'deep-purple');
  assert.deepEqual(a.genres, ['hard rock']);
  assert.throws(() => prepareArtist({ name: 'X', events: [{ year: 1970, kind: 'boh', title: 't' }] }), /kind/);
  assert.throws(() => prepareArtist({ name: 'X', events: [{ kind: 'album', title: 't' }] }), /anno/);
  assert.throws(() => prepareArtist({ name: '' }), /name/);
});

test('intervista: testo senza indicazioni, posizioni delle battute, id iv-', async () => {
  const { stripTagTimes, chunkLines } = await import('../lib/dialogue.mjs');
  const src = [{ title: 'Fonte', url: 'https://example.org' }];
  const s = prepareStory({
    format: 'intervista', title: 'Zombie', artist: 'The Cranberries', year: 1994, tags: ['rock'], sources: src,
    cast: [{ id: 'A', name: 'Anna', voice: 'v1' }, { id: 'B', name: 'Dave', voice: 'v2' }],
    lines: [{ who: 'A', text: '[warmly] Ciao  Dave.' }, { who: 'B', text: '[laughs] Ciao a te! [sighs]' }],
  });
  assert.equal(s.id, 'iv-zombie-the-cranberries');
  assert.equal(s.text, 'Ciao Dave.\n\nCiao a te!');
  assert.deepEqual(s.script.lines.map((l) => s.text.slice(l.c0, l.c1)), ['Ciao Dave.', 'Ciao a te!']);
  assert.deepEqual(s.dialogue.map((l) => l.voice), ['v1', 'v2']);
  assert.throws(() => prepareStory({ format: 'intervista', title: 'x', artist: 'y', year: 1990, tags: ['rock'], sources: src, cast: [{ id: 'A', name: 'A', voice: 'v' }], lines: [{ who: 'Z', text: 'ciao' }] }), /non è nel cast/);

  const raw = '[laughs] Ciao!';
  const t = [...raw].map((_, i) => i / 10);
  const clean = stripTagTimes(raw, t, t);
  assert.equal(clean.characters.join(''), 'Ciao!');
  assert.equal(clean.starts[0], 0.9);
  assert.equal(chunkLines([{ text: 'a'.repeat(1500) }, { text: 'b'.repeat(1500) }, { text: 'c' }]).length, 2);
});

test('voci: velocità di base solo per le voci configurate', async () => {
  const { voiceSpeed, scaleAlignment } = await import('../lib/voices.mjs');
  assert.equal(voiceSpeed('uScy1bXtKz8vPzfdFsFw'), 1.2);
  assert.equal(voiceSpeed('altra-voce'), 1);
  assert.equal(voiceSpeed(null), 1);
  const a = scaleAlignment({ characters: ['a'], starts: [1.2], ends: [2.4] }, 1.2);
  assert.ok(Math.abs(a.starts[0] - 1) < 1e-9 && Math.abs(a.ends[0] - 2) < 1e-9);
});
