// Converte l'allineamento per carattere di ElevenLabs in timing per parola e per frase.
//
// Formato prodotto (tempi in millisecondi, indici di carattere riferiti a `text`,
// intervalli semiaperti [c0, c1)):
// {
//   version: 1,
//   durationMs,
//   words:     [{ c0, c1, s, e }],
//   sentences: [{ c0, c1, s, e, w0, w1 }]   // w0..w1 = indici (inclusi) in `words`
// }
// L'app ricostruisce le parole tagliando `text` con c0/c1, quindi testo e
// timing restano sempre coerenti.

/**
 * Associa a ogni carattere del testo il tempo dell'allineamento. I caratteri
 * dell'allineamento di solito coincidono con il testo; se il servizio ne
 * normalizza qualcuno, il confronto procede con una piccola finestra di ricerca
 * e i tempi mancanti vengono interpolati.
 */
export function mapAlignment(text, { characters, starts, ends }) {
  const n = text.length;
  const s = new Array(n).fill(null);
  const e = new Array(n).fill(null);
  let j = 0;
  const WINDOW = 8;
  for (let i = 0; i < n && j < characters.length; i++) {
    if (characters[j] === text[i]) {
      s[i] = starts[j];
      e[i] = ends[j];
      j++;
      continue;
    }
    // cerca il carattere poco più avanti nell'allineamento
    let found = -1;
    for (let k = j + 1; k < Math.min(characters.length, j + WINDOW); k++) {
      if (characters[k] === text[i]) {
        found = k;
        break;
      }
    }
    if (found >= 0) {
      j = found;
      s[i] = starts[j];
      e[i] = ends[j];
      j++;
    }
    // altrimenti il carattere resta senza tempo e verrà interpolato
  }
  interpolate(s);
  interpolate(e);
  return { starts: s, ends: e };
}

function interpolate(arr) {
  const n = arr.length;
  let prev = -1;
  for (let i = 0; i <= n; i++) {
    if (i < n && arr[i] === null) continue;
    if (i - prev > 1) {
      const a = prev >= 0 ? arr[prev] : i < n ? arr[i] : 0;
      const b = i < n ? arr[i] : a;
      const gap = i - prev;
      for (let k = prev + 1; k < i; k++) arr[k] = a + ((b - a) * (k - prev)) / gap;
    }
    prev = i;
  }
}

const SENTENCE_END = /[.!?…]["»”’)\]]*$/;

export function buildTiming(text, alignment, durationSec) {
  const { starts, ends } = mapAlignment(text, alignment);
  const ms = (x) => Math.round(x * 1000);

  const words = [];
  for (const m of text.matchAll(/\S+/g)) {
    const c0 = m.index;
    const c1 = c0 + m[0].length;
    words.push({ c0, c1, s: ms(starts[c0]), e: ms(ends[c1 - 1]) });
  }
  // tempi monotoni (evita salti all'indietro dovuti all'interpolazione)
  for (let i = 1; i < words.length; i++) {
    if (words[i].s < words[i - 1].s) words[i].s = words[i - 1].s;
    if (words[i].e < words[i].s) words[i].e = words[i].s;
  }

  const sentences = [];
  let w0 = 0;
  for (let i = 0; i < words.length; i++) {
    const w = words[i];
    const token = text.slice(w.c0, w.c1);
    const next = words[i + 1];
    const paragraphBreak = next && /\n\s*\n/.test(text.slice(w.c1, next.c0));
    if (SENTENCE_END.test(token) || paragraphBreak || !next) {
      sentences.push({ c0: words[w0].c0, c1: w.c1, s: words[w0].s, e: w.e, w0, w1: i });
      w0 = i + 1;
    }
  }

  const durationMs = ms(durationSec ?? (words.length ? words.at(-1).e / 1000 : 0));
  return { version: 1, durationMs, words, sentences };
}
