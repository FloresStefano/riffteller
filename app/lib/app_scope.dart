import 'package:flutter/widgets.dart';

import 'api/api_client.dart';
import 'data/progress_store.dart';
import 'player/playback_controller.dart';
import 'ui/nav_controller.dart';

/// Dipendenze condivise dall'app.
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.api,
    required this.playback,
    required this.progress,
    required this.nav,
    required super.child,
  });

  final ApiClient api;
  final PlaybackController playback;
  final ProgressStore progress;
  final NavController nav;

  static AppScope of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!;

  @override
  bool updateShouldNotify(AppScope old) =>
      old.api != api || old.playback != playback || old.progress != progress || old.nav != nav;
}
