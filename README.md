# Riff Teller

Racconti musicali narrati. Il progetto ha due parti:

- un'**app Flutter** (web, iOS, Android) che fa solo da vetrina: ascolto,
  testo sincronizzato, link alla canzone originale;
- una **pipeline locale** con cui Claude Code genera i racconti, li fa leggere
  a una voce ElevenLabs e li pubblica su Cloudflare (R2 + D1 + Worker).

| Cartella    | Contenuto                                                        |
|-------------|------------------------------------------------------------------|
| `app/`      | App Flutter (vetrina)                                            |
| `worker/`   | API Cloudflare Worker                                            |
| `pipeline/` | Script locali: voce, timing, HLS, link, upload                   |
| `prompts/`  | Prompt di generazione, **cifrati con git-crypt**                 |
| `secrets/`  | Chiave git-crypt e `.env` della pipeline (**mai versionati**)    |
| `output/`   | Testi e audio generati (ignorato da git)                         |

Le istruzioni per Claude Code sono in [CLAUDE.md](CLAUDE.md).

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
| `CLOUDFLARE_API_TOKEN`  | dash.cloudflare.com → My Profile → API Tokens → Create Token → Custom: *Workers Scripts:Edit*, *D1:Edit*, *Workers R2 Storage:Edit*, *Cloudflare Pages:Edit*, *Account Settings:Read* |
| `R2_ACCESS_KEY_ID`      | dash.cloudflare.com → R2 → Manage R2 API Tokens → Create API token → *Object Read & Write*, solo sul bucket `riffteller-audio` |
| `R2_SECRET_ACCESS_KEY`  | Stessa schermata del punto sopra (viene mostrato una sola volta)                                             |
| `R2_BUCKET`             | Lascia `riffteller-audio`                                                                                    |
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

## GitHub Secrets

Da impostare in *Settings → Secrets and variables → Actions* del repository.
Nessun'altra chiave va su GitHub.

| Secret                  | Uso                                              |
|-------------------------|--------------------------------------------------|
| `CLOUDFLARE_API_TOKEN`  | Deploy del Worker e della web app su Pages       |
| `CLOUDFLARE_ACCOUNT_ID` | Deploy del Worker e della web app su Pages       |
| `API_BASE_URL`          | Passato alla build web con `--dart-define`       |
| `APP_TOKEN`             | Passato alla build web con `--dart-define`       |
