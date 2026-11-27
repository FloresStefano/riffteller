// Cifra la chiave AES-128 di un racconto con KEY_ENCRYPTION_KEY (AES-256-GCM)
// prima di salvarla in D1. Il formato è compatibile con WebCrypto nel Worker:
// key_enc = base64(cifrato || tag da 16 byte), key_iv = base64(IV da 12 byte).
import { createCipheriv, createDecipheriv, randomBytes } from 'node:crypto';

function kekBuffer(kekB64) {
  const kek = Buffer.from(kekB64 || '', 'base64');
  if (kek.length !== 32) {
    throw new Error('KEY_ENCRYPTION_KEY deve essere 32 byte in base64 (vedi README → "Generare i valori casuali").');
  }
  return kek;
}

export function wrapKey(key, kekB64) {
  const iv = randomBytes(12);
  const c = createCipheriv('aes-256-gcm', kekBuffer(kekB64), iv);
  const enc = Buffer.concat([c.update(key), c.final(), c.getAuthTag()]);
  return { keyEnc: enc.toString('base64'), keyIv: iv.toString('base64') };
}

export function unwrapKey(keyEncB64, keyIvB64, kekB64) {
  const enc = Buffer.from(keyEncB64, 'base64');
  const d = createDecipheriv('aes-256-gcm', kekBuffer(kekB64), Buffer.from(keyIvB64, 'base64'));
  d.setAuthTag(enc.subarray(enc.length - 16));
  return Buffer.concat([d.update(enc.subarray(0, enc.length - 16)), d.final()]);
}
