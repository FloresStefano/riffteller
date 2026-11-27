import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'riff_player.dart';

/// hls.js, caricato in web/index.html.
@JS('Hls')
extension type _Hls._(JSObject _) implements JSObject {
  external factory _Hls([JSObject? config]);
  external static bool isSupported();
  external void loadSource(String url);
  external void attachMedia(web.HTMLMediaElement media);
  external void on(String event, JSFunction callback);
  external void destroy();
}

/// Sul web l'audio passa da hls.js (Media Source Extensions): il token viene
/// aggiunto solo alla richiesta della playlist; chiave e segmenti hanno URL
/// firmati. Gli header no-store del Worker evitano la cache del browser.
class WebPlayer implements RiffPlayer {
  WebPlayer() {
    _audio = web.HTMLAudioElement()
      ..preload = 'auto'
      ..crossOrigin = 'anonymous';
    _on('play', () => _playing.add(true));
    _on('pause', () => _playing.add(false));
    _on('ended', () {
      _playing.add(false);
      _completed.add(true);
    });
    _on('waiting', () => _buffering.add(true));
    _on('playing', () => _buffering.add(false));
    _on('canplay', () => _buffering.add(false));
    _on('durationchange', () {
      final d = _audio.duration;
      if (d.isFinite) _duration.add(Duration(milliseconds: (d * 1000).round()));
    });
  }

  void _on(String type, void Function() f) => _audio.addEventListener(type, ((web.Event _) => f()).toJS);

  late final web.HTMLAudioElement _audio;
  _Hls? _hls;

  final _playing = StreamController<bool>.broadcast();
  final _duration = StreamController<Duration?>.broadcast();
  final _buffering = StreamController<bool>.broadcast();
  final _completed = StreamController<bool>.broadcast();
  final _errors = StreamController<Object>.broadcast();

  @override
  Stream<Duration> get positionStream =>
      Stream.periodic(const Duration(milliseconds: 80), (_) => position).distinct();
  @override
  Stream<bool> get playingStream => _playing.stream;
  @override
  Stream<Duration?> get durationStream => _duration.stream;
  @override
  Stream<bool> get bufferingStream => _buffering.stream;
  @override
  Stream<bool> get completedStream => _completed.stream;
  @override
  Stream<Object> get errorStream => _errors.stream;

  @override
  Duration get position => Duration(milliseconds: (_audio.currentTime * 1000).round());
  @override
  bool get playing => !_audio.paused;

  @override
  Future<void> load({
    required Uri streamUri,
    required Map<String, String> headers,
    required String id,
    required String title,
    String? subtitle,
    Duration? duration,
    Duration start = Duration.zero,
  }) async {
    _hls?.destroy();
    _hls = null;
    if (!_Hls.isSupported()) {
      throw UnsupportedError('Questo browser non supporta lo streaming HLS.');
    }
    final playlist = streamUri.toString();
    final config = JSObject()
      ..['startPosition'] = (start.inMilliseconds / 1000).toJS
      ..['enableWorker'] = true.toJS
      ..['xhrSetup'] = ((web.XMLHttpRequest xhr, JSString url) {
        if (url.toDart == playlist) {
          headers.forEach((k, v) => xhr.setRequestHeader(k, v));
        }
      }).toJS;
    final hls = _Hls(config);
    hls.on(
      'hlsError',
      ((JSString _, JSObject data) {
        final fatal = (data['fatal'] as JSBoolean?)?.toDart ?? false;
        if (fatal) _errors.add(StateError('hls: ${(data['details'] as JSString?)?.toDart}'));
      }).toJS,
    );
    hls.attachMedia(_audio);
    hls.loadSource(playlist);
    _hls = hls;
    _setMediaSession(title, subtitle);
  }

  void _setMediaSession(String title, String? subtitle) {
    try {
      final ms = web.window.navigator.mediaSession;
      ms.metadata = web.MediaMetadata(web.MediaMetadataInit(title: title, artist: subtitle ?? '', album: 'Riff Teller'));
      ms.setActionHandler('play', (() {
        play();
      }).toJS);
      ms.setActionHandler('pause', (() {
        pause();
      }).toJS);
    } catch (_) {
      // Media Session non disponibile: nessun problema.
    }
  }

  @override
  Future<void> play() async {
    try {
      await _audio.play().toDart;
    } catch (e) {
      _errors.add(e);
    }
  }

  @override
  Future<void> pause() async => _audio.pause();

  @override
  Future<void> seek(Duration position) async => _audio.currentTime = position.inMilliseconds / 1000;

  @override
  Future<void> setSpeed(double speed) async => _audio.playbackRate = speed;

  @override
  Future<void> stop() async {
    _audio.pause();
    _hls?.destroy();
    _hls = null;
  }
}

Future<RiffPlayer> createPlatformPlayer() async => WebPlayer();
