#!/usr/bin/env node
// Controlla che i file locali con i segreti esistano e non contengano
// più il segnaposto INSERISCI_QUI. Va lanciato all'inizio di ogni comando
// della pipeline (gli script lo importano e chiamano checkSecrets()).
//
// Uso da riga di comando:
//   node pipeline/check-secrets.mjs            -> file della pipeline
//   node pipeline/check-secrets.mjs worker     -> worker/.dev.vars
//   node pipeline/check-secrets.mjs app        -> app/env/local.json
//   node pipeline/check-secrets.mjs all        -> tutto

import { existsSync, readFileSync } from 'node:fs';
import { dirname, join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';

const PLACEHOLDER = 'INSERISCI_QUI';
export const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');

// Variabili che possono restare vuote.
const OPTIONAL = new Set(['YOUTUBE_API_KEY']);

const FILES = {
  pipeline: [
    { path: 'secrets/.env', kind: 'env', hint: 'copia secrets/.env.example e inserisci i valori (vedi README)' },
    { path: 'secrets/git-crypt.key', kind: 'binary', hint: 'esegui: git-crypt export-key secrets/git-crypt.key' },
  ],
  worker: [
    { path: 'worker/.dev.vars', kind: 'env', hint: 'copia worker/.dev.vars.example e inserisci i valori' },
  ],
  app: [
    { path: 'app/env/local.json', kind: 'json', hint: 'copia app/env/local.json.example e inserisci i valori' },
  ],
};

function checkEnvFile(text) {
  const problems = [];
  for (const raw of text.split(/\r?\n/)) {
    const line = raw.trim();
    if (!line || line.startsWith('#')) continue;
    const eq = line.indexOf('=');
    if (eq < 0) continue;
    const key = line.slice(0, eq).trim();
    const value = line.slice(eq + 1).trim();
    if (value.includes(PLACEHOLDER)) problems.push(`${key} contiene ancora ${PLACEHOLDER}`);
    else if (!value && !OPTIONAL.has(key)) problems.push(`${key} è vuoto`);
  }
  return problems;
}

function checkJsonFile(text) {
  let data;
  try {
    data = JSON.parse(text);
  } catch (e) {
    return [`JSON non valido (${e.message})`];
  }
  return Object.entries(data)
    .filter(([, v]) => typeof v !== 'string' || !v || v.includes(PLACEHOLDER))
    .map(([k]) => `${k} contiene ancora ${PLACEHOLDER} o è vuoto`);
}

export function checkSecrets(scope = 'pipeline') {
  const scopes = scope === 'all' ? Object.keys(FILES) : [scope];
  const errors = [];
  for (const s of scopes) {
    if (!FILES[s]) throw new Error(`Ambito sconosciuto: ${s} (usa pipeline, worker, app o all)`);
    for (const f of FILES[s]) {
      const abs = join(ROOT, f.path);
      if (!existsSync(abs)) {
        errors.push(`✗ ${f.path} manca → ${f.hint}`);
        continue;
      }
      if (f.kind === 'binary') continue;
      const text = readFileSync(abs, 'utf8');
      const problems = f.kind === 'json' ? checkJsonFile(text) : checkEnvFile(text);
      for (const p of problems) errors.push(`✗ ${f.path}: ${p}`);
    }
  }
  if (errors.length) {
    const msg = ['Segreti mancanti o incompleti:', ...errors, '', 'Dove trovare i valori: README.md → "Segreti locali".'].join('\n');
    const err = new Error(msg);
    err.code = 'SECRETS_INCOMPLETE';
    throw err;
  }
  return true;
}

// Esecuzione diretta da riga di comando
const invokedDirectly = process.argv[1] && relative(process.argv[1], fileURLToPath(import.meta.url)) === '';
if (invokedDirectly) {
  try {
    checkSecrets(process.argv[2] || 'pipeline');
    console.log('✓ Segreti presenti e compilati.');
  } catch (e) {
    console.error(e.message);
    process.exit(1);
  }
}
