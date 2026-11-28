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
5. **Carta d'identità dell'artista** (solo al suo primo racconto, o se va
   aggiornata): scrivi `output/artists/<id>.json` (formato in
   `pipeline/lib/artist.mjs`) con origine, anno di fondazione, generi, una
   sintesi di 2-4 frasi, i componenti con ruoli e periodi e 8-15 eventi
   (album, concerti, cambi di formazione, premi). Solo fatti verificati; se
   le fonti non concordano, togli il dettaglio (es. tieni solo l'anno).
6. **Mostra all'utente l'anteprima**: testo, tag, link e fonti, più il costo in
   caratteri ElevenLabs, e la carta d'identità se nuova. Non procedere senza
   una conferma esplicita.
7. Dopo la conferma scrivi `output/<id>/story.json` (formato in
   `pipeline/lib/story.mjs`), **con le fonti usate** in `sources`
   (`[{ "title": "…", "url": "https://…" }]`): l'app le mostra sotto il testo
   con il titolo «Le fonti utilizzate», la voce non le legge. Poi lancia:

   ```bash
   node pipeline/publish.mjs output/<id>/story.json
   ```

   Opzioni: `--dry-run` (solo voce, timing e HLS in locale), `--replace`
   (sostituisce un racconto già pubblicato con lo stesso id).

   Poi, se c'è una carta d'identità nuova:

   ```bash
   node pipeline/artist.mjs output/artists/<id>.json
   ```

   (non consuma crediti; gli eventi dell'artista vengono sostituiti in blocco).

   Per cambiare solo le fonti di un racconto già pubblicato (nessun credito):

   ```bash
   node pipeline/sources.mjs output/<id>/story.json
   ```

### «carica intervista \<titolo> - \<artista> su Riff Teller»

Come il comando precedente, con queste differenze:

- leggi `prompts/interview.md` (cifrato come l'altro): intervista teatrale a
  più voci, **circa 4 minuti** (520-600 parole) per contenere i crediti;
- nell'anteprima mostra cast (con la voce ElevenLabs di ognuno), copione,
  fatti con fonte e «fatto»/«diceria», e il costo stimato (dialogo eleven_v3:
  circa 0,45 crediti per carattere, quindi circa 1.500-1.700 per intervista);
- `story.json` ha `"format": "intervista"`, `cast` (con `voice`) e `lines`
  (formato in `pipeline/lib/story.mjs`); le indicazioni tra parentesi quadre
  vanno in inglese. Il testo mostrato nell'app viene ricavato dalle battute;
- si pubblica con lo stesso `node pipeline/publish.mjs output/<id>/story.json`.

Id dei racconti: `fs-<titolo>-<artista>`; delle interviste `iv-<titolo>-<artista>`. Id degli artisti: lo slug del nome
(es. `deep-purple`); ogni racconto è collegato al suo artista da `artist_id`.

## Pipeline (`pipeline/`)

`publish.mjs` esegue in ordine:

1. controllo dei segreti e di D1 (id già presente);
2. link alla canzone originale (solo fonti ufficiali);
3. ElevenLabs text-to-speech *with-timestamps* (`lib/tts.mjs`): audio e
   allineamento per carattere; se il testo non è cambiato riusa l'audio già
   generato in `output/<id>/` e non consuma crediti;
4. velocità di base della voce (`pipeline/voices.json`, per voice_id: Antonio
   Farina è a 1,2×): la voce viene accelerata con ffmpeg senza cambiare il
   tono, prima della sigla; nell'app 1× corrisponde a questa velocità. Solo
   racconti, non interviste;
5. timing per parola e per frase (`lib/timing.mjs`);
6. **sigla** (`lib/sigla.mjs`): testa musicale prima della voce e coda dopo,
   con il volume della musica adattato a quello della voce; il timing del
   testo viene spostato della durata della testa;
7. ffmpeg: HLS con segmenti AAC mono 48 kbps da circa 10 s, cifrati AES-128
   (`lib/hls.mjs`);
8. upload su Workers KV sotto `stories/<id>/` (`lib/kv.mjs`);
9. inserimento in D1 (`lib/d1.mjs`) con la chiave AES cifrata con
   `KEY_ENCRYPTION_KEY` (`lib/keywrap.mjs`).

### Sigla

- Musica: `pipeline/sigla/sigla.mp3` (non versionata). Tempi e volume:
  `pipeline/sigla/sigla.json`.
- Schema: 10 s di musica → sfuma in 4 s → 2 s di silenzio → **voce** → 2 s di
  silenzio → la musica riparte da dove si era fermata, sale in 4 s → 10 s piena
  → sfuma piano in 6 s.
- Per cambiare sigla a tutti i racconti: sostituisci il file (e i tempi, se
  servono) e ripubblica ognuno con
  `node pipeline/publish.mjs output/<id>/story.json --replace`.
  La voce già generata viene riusata se il testo non cambia: **nessun credito
  ElevenLabs**. `--rigenera-voce` la rifà (consuma crediti), `--senza-sigla`
  pubblica solo la voce.

Test: `cd pipeline && npm test` (non usa servizi esterni). Testi e audio
intermedi vanno in `output/` (ignorata da git). Lo schema D1 è in
`worker/migrations/`.

Le interviste passano dallo stesso `publish.mjs`: al posto del punto 3 c'è il
dialogo a più voci (`lib/dialogue.mjs`, ElevenLabs text-to-dialogue
*with-timestamps*, modello eleven_v3), che non usa `ELEVENLABS_VOICE_ID` né
`ELEVENLABS_MODEL_ID` ma le voci del cast. Il resto (sigla, HLS, D1) è uguale.

## App (`app/`)

Due formati, distinti da `stories.format`: **racconto** (una voce) e
**intervista** (più voci, con il nome di chi parla sopra ogni battuta).

Tre sezioni con menù fisso: **Scopri** (testata con il logo, ricerca, filtri,
fila delle interviste, catalogo dei racconti), **Artisti** (elenco → pagina artista con carta d'identità,
formazione, canzoni raccontate, tappe) e **Linea del tempo** (decenni →
anni; con 1-2 artisti scelti compaiono anche i loro eventi, e con 2 il
confronto affiancato).

Design system in `app/lib/ui/` (colori, spaziature, tipografia, componenti):
usa quei valori invece di numeri e colori scritti a mano. Tema scuro "forgia"
(antracite, rame, fuoco) ripreso dal logo (`app/assets/images/logo.webp`). La scritta del marchio
(`wordmark.webp`, widget `Wordmark` in `app/lib/ui/widgets/brand.dart`) va
usata al posto di un testo "Riff Teller" in tutte le pagine.

## Segreti

- Non leggere, stampare o committare il contenuto di `secrets/`,
  `worker/.dev.vars` o `app/env/local.json`.
- L'hook `.githooks/pre-commit` blocca questi file; non usare `--no-verify`.
- Prima di creare risorse su Cloudflare (KV, D1, Worker) chiedi conferma
  all'utente.
