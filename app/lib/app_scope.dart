import 'package:flutter/widgets.dart';

import 'api/api_client.dart';
import 'player/playback_controller.dart';

/// Dipendenze condivise dall'app.
class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.api, required this.playback, required super.child});

  final ApiClient api;
  final PlaybackController playback;

  static AppScope of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!;

  @override
  bool updateShouldNotify(AppScope old) => old.api != api || old.playback != playback;
}
