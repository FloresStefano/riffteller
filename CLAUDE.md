# Riff Teller – istruzioni per Claude Code

Riff Teller pubblica racconti musicali narrati. Claude Code scrive i testi,
la pipeline locale li trasforma in audio e li pubblica su Cloudflare, l'app
Flutter li mostra.

## Regole di stile

Le regole di scrittura sono **solo** nei prompt cifrati in `prompts/`:

- `prompts/famous-song.md` – racconti sulle singole canzoni
- `prompts/accadde-oggi.md` – episodi sugli eventi musicali di una data

Leggili sempre prima di scrivere. Se risultano binari illeggibili il repo è
bloccato: esegui `git-crypt unlock secrets/git-crypt.key`. Non copiare il
contenuto dei prompt in altri file versionati, issue o messaggi di commit.

Vincoli tecnici che valgono sempre:

- **Mai versi delle canzoni**, né in originale né tradotti.
- Per *Accadde oggi*, mai eventi già pubblicati per la stessa data (controlla
  D1 prima di scegliere).

## Comandi

### «carica \<titolo> - \<artista> su Riff Teller»

Racconto per la sezione **Famous Song**.

### «nuovo accadde oggi» (opzionale: una data)

Episodio per la sezione **Accadde oggi**. Senza data si usa quella di oggi.

### Flusso per entrambi

1. Esegui `node pipeline/check-secrets.mjs`: se fallisce, fermati e indica
   all'utente quali valori mancano.
2. Leggi il prompt corrispondente in `prompts/`.
3. Per *Accadde oggi*: recupera da D1 gli eventi già pubblicati per quel
   giorno e mese.
4. Scrivi il racconto, poi verifica date e fatti su fonti affidabili.
5. Solo *Famous Song*: cerca i link ufficiali alla canzone (Apple Music via
   iTunes Search API, ricerche YouTube Music e Spotify, video ufficiale via
   YouTube Data API se la chiave c'è).
6. **Mostra all'utente l'anteprima**: testo, tag, link e fonti. Non procedere
   senza una conferma esplicita.
7. Dopo la conferma lancia la pipeline e pubblica.

## Pipeline (`pipeline/`)

1. ElevenLabs text-to-speech *with-timestamps*: audio e allineamento per
   carattere.
2. Allineamento convertito in timing per parola e per frase (JSON).
3. ffmpeg: HLS con segmenti AAC mono 48 kbps da circa 10 s, cifrati AES-128.
4. Upload dei segmenti su R2 (bucket privato, API S3).
5. Link alla canzone originale (solo Famous Song, solo fonti ufficiali).
6. Inserimento in D1, con la chiave AES cifrata con `KEY_ENCRYPTION_KEY`.

Ogni comando della pipeline chiama `checkSecrets()` all'avvio. Testi e audio
intermedi vanno in `output/` (ignorata da git).

## Segreti

- Non leggere, stampare o committare il contenuto di `secrets/`,
  `worker/.dev.vars` o `app/env/local.json`.
- L'hook `.githooks/pre-commit` blocca questi file; non usare `--no-verify`.
- Prima di creare risorse su Cloudflare (R2, D1, Worker, Pages) chiedi
  conferma all'utente.
