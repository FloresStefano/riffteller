# Riff Teller

Racconti musicali narrati. Il progetto ha due parti:

- un'**app Flutter** (web, iOS, Android) che fa solo da vetrina: ascolto,
  testo sincronizzato, link alla canzone originale;
- una **pipeline locale** con cui Claude Code genera i racconti, li fa leggere
  a una voce ElevenLabs e li pubblica su Cloudflare (Workers KV + D1 + Worker).

Tutto sta nei piani gratuiti di Cloudflare, senza carta di credito. L'audio è
su Workers KV (privato): il limite gratuito di 1 GB basta per circa 500
racconti, e 100.000 letture al giorno corrispondono a circa 3.000 ascolti al
giorno. Oltre, si può passare a R2 cambiando solo `pipeline/lib/kv.mjs` e la
lettura in `worker/src/index.js`.

| Cartella    | Contenuto                                                        |
|-------------|------------------------------------------------------------------|
| `app/`      | App Flutter (vetrina)                                            |
| `worker/`   | API Cloudflare Worker                                            |
| `pipeline/` | Script locali: voce, timing, sigla, HLS, link, upload            |
| `prompts/`  | Prompt di generazione, **cifrati con git-crypt**                 |
| `secrets/`  | Chiave git-crypt e `.env` della pipeline (**mai versionati**)    |
| `output/`   | Testi e audio generati (ignorato da git)                         |

Le istruzioni per Claude Code sono in [CLAUDE.md](CLAUDE.md).

### Sigla

Ogni racconto ha una testa e una coda musicale. Il brano va in
`pipeline/sigla/sigla.mp3`: **non è versionato**, perché le licenze dei
brani gratuiti di solito non permettono di ridistribuire il file così com'è.
Dopo un clone va rimesso a mano. Tempi e volume sono in
`pipeline/sigla/sigla.json`; lo schema è descritto in CLAUDE.md.

## Prerequisiti

Flutter SDK, Node 20+, ffmpeg, git-crypt, wrangler (`npm install -g wrangler`).

## Setup dopo il clone

```bash
# 1. Attiva l'hook che blocca il commit dei segreti
git config core.hooksPath .githooks

# 2. Sblocca i prompt cifrati (serve la chiave, che NON è nel repo)
git-crypt unlock secrets/git-crypt.key

# 3. Crea i file locali dai modelli e inserisci i valori veri
cp secrets/.env.example secrets/.env
cp worker/.dev.vars.example worker/.dev.vars
cp app/env/local.json.example app/env/local.json

# 4. Controlla che non ci siano segnaposto rimasti
node pipeline/check-secrets.mjs all
```

Senza la chiave git-crypt i file in `prompts/` restano binari illeggibili:
conserva `secrets/git-crypt.key` in un posto sicuro (password manager), perché
se la perdi i prompt versionati non sono più recuperabili.

## Segreti locali

Tutti i file qui sotto sono nel `.gitignore` e bloccati dall'hook pre-commit.
Il valore `INSERISCI_QUI` va sostituito; `pipeline/check-secrets.mjs` si ferma
con un errore finché ne resta anche uno.

### `secrets/.env` (pipeline)

| Variabile               | Dove si prende                                                                                               |
|-------------------------|--------------------------------------------------------------------------------------------------------------|
| `ELEVENLABS_API_KEY`    | elevenlabs.io → Developers → API Keys → Create API key (permesso Text to Speech)                             |
| `ELEVENLABS_VOICE_ID`   | elevenlabs.io → Voices → scegli una voce italiana narrativa → menu ⋯ → Copy voice ID                         |
| `ELEVENLABS_MODEL_ID`   | Lascia `eleven_multilingual_v2` (supporta l'italiano)                                                        |
| `CLOUDFLARE_ACCOUNT_ID` | dash.cloudflare.com → home dell'account, colonna destra «Account ID» (oppure `wrangler whoami`)              |
| `CLOUDFLARE_API_TOKEN`  | dash.cloudflare.com → My Profile → API Tokens → Create Token → Custom token, permessi a livello di *Account*: *Workers Scripts:Edit*, *Workers KV Storage:Edit*, *D1:Edit*, *Cloudflare Pages:Edit*, *Account Settings:Read* |
| `D1_DATABASE_NAME`      | Lascia `riffteller`                                                                                          |
| `KEY_ENCRYPTION_KEY`    | Generala tu (vedi sotto). **Deve essere identica** in `worker/.dev.vars` e nel secret del Worker            |
| `YOUTUBE_API_KEY`       | Facoltativa. console.cloud.google.com → abilita *YouTube Data API v3* → Credentials → Create API key         |

### `worker/.dev.vars` (Worker in locale)

| Variabile            | Dove si prende                                                       |
|----------------------|----------------------------------------------------------------------|
| `SIGNING_SECRET`     | Generala tu (firma HMAC degli URL dei segmenti)                      |
| `APP_TOKEN`          | Generalo tu; lo stesso valore va in `app/env/local.json`             |
| `KEY_ENCRYPTION_KEY` | Lo stesso valore di `secrets/.env`                                   |

In produzione questi valori **non** vanno in `wrangler.toml`, ma si impostano
con:

```bash
cd worker
wrangler secret put SIGNING_SECRET
wrangler secret put APP_TOKEN
wrangler secret put KEY_ENCRYPTION_KEY
```

### `app/env/local.json` (app Flutter)

| Chiave         | Dove si prende                                                                    |
|----------------|-----------------------------------------------------------------------------------|
| `API_BASE_URL` | URL del Worker dopo il deploy, es. `https://riffteller-api.<tuo-sottodominio>.workers.dev` |
| `APP_TOKEN`    | Lo stesso valore di `worker/.dev.vars`                                            |

Uso: `flutter run --dart-define-from-file=env/local.json` (dalla cartella `app/`).

### Generare i valori casuali

```bash
node -e "console.log(require('crypto').randomBytes(32).toString('base64'))"
```

Esegui il comando una volta per ciascuno di `KEY_ENCRYPTION_KEY`,
`SIGNING_SECRET` e `APP_TOKEN`.

## Risorse Cloudflare (una volta sola)

```bash
wrangler login
wrangler kv namespace create riffteller-audio       # copia l'id in worker/wrangler.toml ([[kv_namespaces]])
wrangler d1 create riffteller                        # copia il database_id in worker/wrangler.toml
cd worker
wrangler d1 migrations apply riffteller --remote     # crea le tabelle
wrangler secret put SIGNING_SECRET
wrangler secret put APP_TOKEN
wrangler secret put KEY_ENCRYPTION_KEY
wrangler deploy                                      # stampa l'URL → API_BASE_URL
```

## Worker (`worker/`)

| Endpoint                         | Accesso                     | Contenuto                                            |
|----------------------------------|-----------------------------|------------------------------------------------------|
| `GET /stories?q=&page=&decade=&genre=&sort=` | token app       | catalogo, 20 per pagina; `decade=1970`, `genre=rock` (primo tag), `sort=recent`, `year` o `title` |
| `GET /facets`                    | token app                   | decenni e generi disponibili, per i filtri dell'app   |
| `GET /artists`                   | token app                   | artisti con almeno un racconto                        |
| `GET /artists/:id`               | token app                   | carta d'identità, eventi, racconti                    |
| `GET /timeline?artists=a,b`      | token app                   | linea del tempo; eventi solo con 1-2 artisti scelti   |
| `GET /stories/:id`               | token app                   | testo, timing, link, metadati                        |
| `GET /stream/:id`                | token app                   | playlist HLS con URL firmati validi 5 minuti         |
| `GET /key/:id`                   | URL firmato, legato all'IP  | chiave AES-128 del racconto                          |
| `GET /seg/:id/:name`             | URL firmato                 | segmento HLS letto da Workers KV                     |

Il token va nell'header `X-App-Token`. `/key` e `/seg` vengono chiamati
direttamente dal player, che su iOS e sul web non può aggiungere header: il
token viene controllato quando `/stream` emette gli URL firmati. Tutte le
risposte hanno `Cache-Control: no-store`; CORS solo per `ALLOWED_ORIGINS`
(in `wrangler.toml`); rate limiting per IP.

```bash
cd worker
npm test              # unit test (firma, playlist, CORS, chiavi, ricerca)
npm run test:e2e      # prova completa in locale con D1/KV simulati (non tocca Cloudflare)
npm run dev           # Worker in locale con .dev.vars
```

## App (`app/`)

Vedi [app/README.md](app/README.md). Per Android serve Android Studio (SDK);
per iOS serve un Mac con Xcode.

## GitHub Actions

- `.github/workflows/web.yml` – analisi, test, build web Flutter (CanvasKit) e
  deploy su Cloudflare come Worker con file statici (`app/wrangler.jsonc`, Pages ora fa parte di Workers).
- `.github/workflows/worker.yml` – test, migrazioni D1 e deploy del Worker.

Indirizzi attuali: web app https://riffteller.explore-ai.workers.dev, API https://riffteller-api.explore-ai.workers.dev.

## GitHub Secrets

Da impostare in *Settings → Secrets and variables → Actions* del repository.
Nessun'altra chiave va su GitHub.

| Secret                  | Uso                                              |
|-------------------------|--------------------------------------------------|
| `CLOUDFLARE_API_TOKEN`  | Deploy del Worker e della web app               |
| `CLOUDFLARE_ACCOUNT_ID` | Deploy del Worker e della web app               |
| `API_BASE_URL`          | Passato alla build web con `--dart-define`       |
| `APP_TOKEN`             | Passato alla build web con `--dart-define`       |
