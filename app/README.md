# Riff Teller – app Flutter

App vetrina (web, iOS, Android): nessuna chiave API e nessuna logica di
generazione. Testo, timing e audio arrivano solo dal Worker.

```bash
flutter pub get
flutter run --dart-define-from-file=env/local.json          # mobile
flutter run -d chrome --dart-define-from-file=env/local.json   # web
flutter test
```

- `lib/api/` – client del Worker e modelli
- `lib/player/` – just_audio + audio_service su mobile, hls.js sul web; ricarica
  la playlist se gli URL firmati scadono durante una pausa lunga
- `lib/widgets/synced_text.dart` – testo sincronizzato (frase e parola), tocco
  su una frase = salto nell'audio, testo non selezionabile
- `lib/ui/` – design system: colori, spaziature, tipografia (`tokens.dart`,
  `app_theme.dart`) e componenti (copertine vinile, card, mini-player, stati
  vuoti e di errore, segnaposto di caricamento)
- `lib/screens/` – welcome page (primo avvio), home Famous Song (in evidenza,
  continua ad ascoltare, filtri per decennio e genere, ricerca, griglia),
  player completo
- `lib/data/progress_store.dart` – punto di ascolto salvato in locale (solo la
  posizione, mai l'audio)

Protezioni: renderer CanvasKit sul web (`web/flutter_bootstrap.js`),
`FLAG_SECURE` su Android (`MainActivity.kt`), nessun download né cache su disco
degli audio.

## Prova in locale senza Cloudflare

Dalla radice del repo:

```bash
node worker/scripts/demo-local.mjs     # Worker su http://127.0.0.1:8788 con dati finti
```

Poi costruisci l'app con `API_BASE_URL=http://127.0.0.1:8788` e l'`APP_TOKEN`
di `worker/.dev.vars`, e servi `build/web` con `node tool/serve_web.mjs`.
