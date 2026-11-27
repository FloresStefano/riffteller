import 'dart:async';

import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../data/progress_store.dart';
import 'player_native.dart' if (dart.library.js_interop) 'player_web.dart';
import 'riff_player.dart';

/// Stato di riproduzione condiviso dall'app (schermata del racconto e
/// mini-player). Salva il punto di ascolto per "Continua ad ascoltare" e
/// gestisce la scadenza degli URL firmati: se dopo una lunga pausa il Worker
/// rifiuta segmenti o chiave, ricarica la playlist e riprende dallo stesso punto.
class PlaybackController extends ChangeNotifier {
  PlaybackController(this.api, this.progress);
  final ApiClient api;
  final ProgressStore progress;

  RiffPlayer? _player;
  StoryDetail? story;
  bool playing = false;
  bool buffering = false;
  bool loading = false;
  Duration position = Duration.zero;
  Duration? duration;
  double speed = 1.0;
  String? error;

  final _subs = <StreamSubscription>[];
  int _retries = 0;
  DateTime? _lastRetry;
  DateTime _lastSave = DateTime.fromMillisecondsSinceEpoch(0);

  final ValueNotifier<Duration> positionNotifier = ValueNotifier(Duration.zero);

  Future<RiffPlayer> _ensurePlayer() async {
    if (_player != null) return _player!;
    final p = await createPlatformPlayer();
    _subs.addAll([
      p.playingStream.listen((v) {
        playing = v;
        if (!v) _saveProgress(force: true);
        notifyListeners();
      }),
      p.bufferingStream.listen((v) {
        buffering = v;
        notifyListeners();
      }),
      p.durationStream.listen((d) {
        if (d != null && d > Duration.zero) {
          duration = d;
          notifyListeners();
        }
      }),
      p.positionStream.listen((d) {
        position = d;
        positionNotifier.value = d;
        if (playing) _saveProgress();
      }),
      p.completedStream.listen((done) {
        if (done) {
          playing = false;
          final s = story;
          if (s != null) progress.save(s.summary, s.summary.duration);
          notifyListeners();
        }
      }),
      p.errorStream.listen(_onError),
    ]);
    _player = p;
    return p;
  }

  void _saveProgress({bool force = false}) {
    final s = story;
    if (s == null || position <= Duration.zero) return;
    final now = DateTime.now();
    if (!force && now.difference(_lastSave) < const Duration(seconds: 5)) return;
    _lastSave = now;
    progress.save(s.summary, position);
  }

  bool isCurrent(String id) => story?.summary.id == id;

  /// Apre un racconto. Se era stato ascoltato a metà, riprende da lì.
  Future<void> open(StoryDetail detail, {bool autoplay = true}) async {
    if (isCurrent(detail.summary.id)) {
      if (autoplay && !playing) await play();
      return;
    }
    _saveProgress(force: true);
    story = detail;
    error = null;
    final saved = progress.of(detail.summary.id);
    final start = saved != null && saved.fraction < 0.95 ? saved.position : Duration.zero;
    position = start;
    positionNotifier.value = start;
    duration = detail.summary.duration;
    _retries = 0;
    notifyListeners();
    await _load(start);
    if (autoplay) await play();
  }

  Future<void> _load(Duration start) async {
    final s = story;
    if (s == null) return;
    loading = true;
    notifyListeners();
    final p = await _ensurePlayer();
    try {
      await p.load(
        streamUri: api.streamUri(s.summary.id),
        headers: api.headers,
        id: s.summary.id,
        title: s.summary.title,
        subtitle: s.summary.artist,
        duration: s.summary.duration,
        start: start,
      );
      await p.setSpeed(speed);
    } catch (e) {
      error = 'Non riesco a caricare l’audio. Controlla la connessione e riprova.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> _onError(Object e) async {
    final now = DateTime.now();
    if (_lastRetry != null && now.difference(_lastRetry!) > const Duration(minutes: 2)) _retries = 0;
    if (_retries >= 3) {
      error = 'La riproduzione si è interrotta. Tocca play per riprovare.';
      notifyListeners();
      return;
    }
    _retries++;
    _lastRetry = now;
    final wasPlaying = playing;
    await _load(position);
    if (wasPlaying) await play();
  }

  Future<void> play() async {
    if (error != null) {
      error = null;
      _retries = 0;
      await _load(position);
    }
    await (await _ensurePlayer()).play();
  }

  Future<void> pause() async => (await _ensurePlayer()).pause();
  Future<void> toggle() => playing ? pause() : play();

  Future<void> seek(Duration to) async {
    final max = duration ?? to;
    final clamped = to < Duration.zero ? Duration.zero : (to > max ? max : to);
    position = clamped;
    positionNotifier.value = clamped;
    await (await _ensurePlayer()).seek(clamped);
    _saveProgress(force: true);
  }

  Future<void> skip(int seconds) => seek(position + Duration(seconds: seconds));

  Future<void> toggleSpeed() async {
    speed = speed == 1.0 ? 1.25 : 1.0;
    notifyListeners();
    await (await _ensurePlayer()).setSpeed(speed);
  }

  Future<void> close() async {
    _saveProgress(force: true);
    await _player?.stop();
    story = null;
    playing = false;
    notifyListeners();
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    positionNotifier.dispose();
    super.dispose();
  }
}
