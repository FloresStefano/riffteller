// Carica secrets/.env dopo aver verificato che sia completo.
import { join } from 'node:path';
import { checkSecrets, ROOT } from '../check-secrets.mjs';

export { ROOT };
export const OUTPUT_DIR = join(ROOT, 'output');

let loaded = false;

/** Verifica i segreti e li carica in process.env. Da chiamare all'avvio di ogni comando. */
export function loadConfig() {
  checkSecrets('pipeline');
  if (!loaded) {
    process.loadEnvFile(join(ROOT, 'secrets', '.env'));
    loaded = true;
  }
  const e = process.env;
  return {
    elevenlabs: {
      apiKey: e.ELEVENLABS_API_KEY,
      voiceId: e.ELEVENLABS_VOICE_ID,
      modelId: e.ELEVENLABS_MODEL_ID || 'eleven_multilingual_v2',
    },
    cloudflare: {
      accountId: e.CLOUDFLARE_ACCOUNT_ID,
      apiToken: e.CLOUDFLARE_API_TOKEN,
      d1Name: e.D1_DATABASE_NAME || 'riffteller',
    },
    r2: {
      accessKeyId: e.R2_ACCESS_KEY_ID,
      secretAccessKey: e.R2_SECRET_ACCESS_KEY,
      bucket: e.R2_BUCKET || 'riffteller-audio',
    },
    kek: e.KEY_ENCRYPTION_KEY,
    youtubeApiKey: e.YOUTUBE_API_KEY || '',
  };
}
