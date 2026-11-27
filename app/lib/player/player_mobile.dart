import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

import 'riff_player.dart';

/// Handler di audio_service: notifica, controlli dalla schermata di blocco e
/// riproduzione in background.
class RiffAudioHandler extends BaseAudioHandler with SeekHandler {
  RiffAudioHandler() {
    player.playbackEventStream.listen(
      (e) => playbackState.add(_state(e)),
      onError: (Object e, StackTrace _) => errors.add(e),
    );
  }

  final player = AudioPlayer();
  final errors = StreamController<Object>.broadcast();

  PlaybackState _state(PlaybackEvent event) => playbackState.value.copyWith(
        controls: [
          MediaControl.rewind,
          if (player.playing) MediaControl.pause else MediaControl.play,
          MediaControl.fastForward,
        ],
        systemActions: const {MediaAction.seek, MediaAction.seekForward, MediaAction.seekBackward},
        androidCompactActionIndices: const [0, 1, 2],
        processingState: const {
          ProcessingState.idle: AudioProcessingState.idle,
          ProcessingState.loading: AudioProcessingState.loading,
          ProcessingState.buffering: AudioProcessingState.buffering,
          ProcessingState.ready: AudioProcessingState.ready,
          ProcessingState.completed: AudioProcessingState.completed,
        }[player.processingState]!,
        playing: player.playing,
        updatePosition: player.position,
        bufferedPosition: player.bufferedPosition,
        speed: player.speed,
      );

  @override
  Future<void> play() => player.play();
  @override
  Future<void> pause() => player.pause();
  @override
  Future<void> seek(Duration position) => player.seek(position);
  @override
  Future<void> stop() async {
    await player.stop();
    await super.stop();
  }

  @override
  Future<void> fastForward() => player.seek(player.position + const Duration(seconds: 10));
  @override
  Future<void> rewind() {
    final p = player.position - const Duration(seconds: 10);
    return player.seek(p.isNegative ? Duration.zero : p);
  }

  @override
  Future<void> setSpeed(double speed) => player.setSpeed(speed);
}

class MobilePlayer implements RiffPlayer {
  MobilePlayer(this.handler);
  final RiffAudioHandler handler;
  AudioPlayer get _p => handler.player;

  @override
  Stream<Duration> get positionStream => _p.createPositionStream(
        minPeriod: const Duration(milliseconds: 60),
        maxPeriod: const Duration(milliseconds: 200),
      );
  @override
  Stream<bool> get playingStream => _p.playingStream;
  @override
  Stream<Duration?> get durationStream => _p.durationStream;
  @override
  Stream<bool> get bufferingStream => _p.processingStateStream
      .map((s) => s == ProcessingState.loading || s == ProcessingState.buffering);
  @override
  Stream<bool> get completedStream => _p.processingStateStream.map((s) => s == ProcessingState.completed);
  @override
  Stream<Object> get errorStream => handler.errors.stream;
  @override
  Duration get position => _p.position;
  @override
  bool get playing => _p.playing;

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
    handler.mediaItem.add(MediaItem(
      id: id,
      title: title,
      artist: subtitle,
      album: 'Riff Teller',
      duration: duration,
    ));
    // Su Android l'header arriva a ExoPlayer; chiave e segmenti usano URL
    // firmati e non hanno bisogno del token. Nessuna LockCachingAudioSource:
    // niente cache su disco.
    await _p.setAudioSource(
      AudioSource.uri(streamUri, headers: headers),
      initialPosition: start,
    );
  }

  @override
  Future<void> play() => handler.play();
  @override
  Future<void> pause() => handler.pause();
  @override
  Future<void> seek(Duration position) => handler.seek(position);
  @override
  Future<void> setSpeed(double speed) => handler.setSpeed(speed);
  @override
  Future<void> stop() => handler.stop();
}

Future<RiffPlayer> createMobilePlayer() async {
  final handler = await AudioService.init(
    builder: RiffAudioHandler.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'it.riffteller.audio',
      androidNotificationChannelName: 'Riff Teller',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
    ),
  );
  return MobilePlayer(handler);
}
