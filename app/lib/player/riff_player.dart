import 'dart:async';

/// Motore audio specifico per piattaforma (just_audio + audio_service su
/// mobile, hls.js sul web). Nessun download e nessuna cache su disco: l'audio
/// arriva solo in streaming HLS dal Worker.
abstract class RiffPlayer {
  Stream<Duration> get positionStream;
  Stream<bool> get playingStream;
  Stream<Duration?> get durationStream;
  Stream<bool> get bufferingStream;
  Stream<bool> get completedStream;

  /// Errori di riproduzione (es. URL firmati scaduti dopo una lunga pausa).
  Stream<Object> get errorStream;

  Duration get position;
  bool get playing;

  Future<void> load({
    required Uri streamUri,
    required Map<String, String> headers,
    required String id,
    required String title,
    String? subtitle,
    Duration? duration,
    Duration start = Duration.zero,
  });

  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> setSpeed(double speed);
  Future<void> stop();
}
