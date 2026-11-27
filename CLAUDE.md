# Riff Teller – istruzioni per Claude Code

Riff Teller pubblica racconti musicali narrati sulle canzoni famose (sezione
**Famous Song**). Claude Code scrive i testi, la pipeline locale li trasforma
in audio e li pubblica su Cloudflare, l'app Flutter li mostra.

## Regole di stile

Le regole di scrittura sono **solo** nel prompt cifrato
`prompts/famous-song.md`. Leggilo sempre prima di scrivere. Se risulta binario
illeggibile il repo è bloccato: esegui `git-crypt unlock secrets/git-crypt.key`.
Non copiare il contenuto del prompt in altri file versionati, issue o messaggi
di commit.

Vincoli tecnici che valgono sempre:

- **Mai versi delle canzoni**, né in originale né tradotti.
- `year` è obbligatorio e il **primo tag è il genere principale**: l'app li usa
  per i filtri per decennio e genere. Riusa i generi già presenti quando ha senso.

## Comando

### «carica \<titolo> - \<artista> su Riff Teller»

1. Esegui `node pipeline/check-secrets.mjs`: se fallisce, fermati e indica
   all'utente quali valori mancano.
2. Leggi `prompts/famous-song.md`.
3. Scrivi il racconto, poi verifica date e fatti su fonti affidabili.
4. `node pipeline/links.mjs "<titolo>" "<artista>"` trova i link ufficiali
   (Apple Music via iTunes Search API, ricerche YouTube Music e Spotify, video
   ufficiale via YouTube Data API se la chiave c'è). Controlla che il link
   Apple punti alla versione originale.
5. **Mostra all'utente l'anteprima**: testo, tag, link e fonti, più il costo in
   caratteri ElevenLabs. Non procedere senza una conferma esplicita.
6. Dopo la conferma scrivi `output/<id>/story.json` (formato in
   `pipeline/lib/story.mjs`) e lancia:

   ```bash
   node pipeline/publish.mjs output/<id>/story.json
   ```

   Opzioni: `--dry-run` (solo voce, timing e HLS in locale), `--replace`
   (sostituisce un racconto già pubblicato con lo stesso id).

Id dei racconti: `fs-<titolo>-<artista>`.

## Pipeline (`pipeline/`)

`publish.mjs` esegue in ordine:

1. controllo dei segreti e di D1 (id già presente);
2. link alla canzone originale (solo fonti ufficiali);
3. ElevenLabs text-to-speech *with-timestamps* (`lib/tts.mjs`): audio e
   allineamento per carattere; se il testo non è cambiato riusa l'audio già
   generato in `output/<id>/` e non consuma crediti;
4. timing per parola e per frase (`lib/timing.mjs`);
5. ffmpeg: HLS con segmenti AAC mono 48 kbps da circa 10 s, cifrati AES-128
   (`lib/hls.mjs`);
6. upload su Workers KV sotto `stories/<id>/` (`lib/kv.mjs`);
7. inserimento in D1 (`lib/d1.mjs`) con la chiave AES cifrata con
   `KEY_ENCRYPTION_KEY` (`lib/keywrap.mjs`).

Test: `cd pipeline && npm test` (non usa servizi esterni). Testi e audio
intermedi vanno in `output/` (ignorata da git). Lo schema D1 è in
`worker/migrations/`.

## App (`app/`)

Design system in `app/lib/ui/` (colori, spaziature, tipografia, componenti):
usa quei valori invece di numeri e colori scritti a mano. Tema scuro "vintage"
ripreso dal logo (`app/assets/images/welcome.webp`).

## Segreti

- Non leggere, stampare o committare il contenuto di `secrets/`,
  `worker/.dev.vars` o `app/env/local.json`.
- L'hook `.githooks/pre-commit` blocca questi file; non usare `--no-verify`.
- Prima di creare risorse su Cloudflare (KV, D1, Worker) chiedi conferma
  all'utente.
