// Upload su R2 (bucket privato) tramite API compatibile S3.
import { PutObjectCommand, S3Client } from '@aws-sdk/client-s3';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';

const TYPES = {
  '.ts': 'video/mp2t',
  '.m3u8': 'application/vnd.apple.mpegurl',
};

export function r2Client(cfg) {
  return new S3Client({
    region: 'auto',
    endpoint: `https://${cfg.cloudflare.accountId}.r2.cloudflarestorage.com`,
    credentials: { accessKeyId: cfg.r2.accessKeyId, secretAccessKey: cfg.r2.secretAccessKey },
  });
}

/** Carica playlist e segmenti sotto `prefix/`. */
export async function uploadHls(cfg, prefix, hls) {
  const client = r2Client(cfg);
  const files = ['index.m3u8', ...hls.segments];
  let n = 0;
  for (const name of files) {
    const ext = name.slice(name.lastIndexOf('.'));
    await client.send(
      new PutObjectCommand({
        Bucket: cfg.r2.bucket,
        Key: `${prefix}/${name}`,
        Body: readFileSync(join(hls.dir, name)),
        ContentType: TYPES[ext] || 'application/octet-stream',
      }),
    );
    n++;
    process.stdout.write(`\r  · R2: ${n}/${files.length} file caricati`);
  }
  process.stdout.write('\n');
}
