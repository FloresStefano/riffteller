import { spawn } from 'node:child_process';

/** Esegue un comando e restituisce stdout; errore con stderr se l'uscita non è 0. */
export function run(cmd, args, { cwd, shell = false } = {}) {
  return new Promise((resolve, reject) => {
    const p = spawn(cmd, args, { cwd, shell, windowsHide: true });
    let out = '';
    let err = '';
    p.stdout.on('data', (d) => (out += d));
    p.stderr.on('data', (d) => (err += d));
    p.on('error', (e) =>
      reject(e.code === 'ENOENT' ? new Error(`${cmd} non trovato: è installato e nel PATH?`) : e),
    );
    p.on('close', (code) =>
      code === 0 ? resolve(out) : reject(new Error(`${cmd} è uscito con codice ${code}:\n${err.slice(-2000)}`)),
    );
  });
}

/** Durata di un file audio in secondi. */
export async function ffprobeDuration(path) {
  const out = await run('ffprobe', ['-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', path]);
  const d = parseFloat(out.trim());
  if (!Number.isFinite(d)) throw new Error(`Durata non leggibile per ${path}`);
  return d;
}
