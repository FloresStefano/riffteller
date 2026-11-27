import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api/api_client.dart';
import 'app_scope.dart';
import 'config.dart';
import 'data/progress_store.dart';
import 'player/playback_controller.dart';
import 'screens/home_screen.dart';
import 'screens/welcome_screen.dart';
import 'ui/app_theme.dart';
import 'ui/tokens.dart';
import 'ui/widgets/states.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final api = ApiClient();
  final progress = ProgressStore(prefs);
  runApp(RiffTellerApp(api: api, progress: progress, playback: PlaybackController(api, progress)));
}

class RiffTellerApp extends StatelessWidget {
  const RiffTellerApp({super.key, required this.api, required this.playback, required this.progress});
  final ApiClient api;
  final PlaybackController playback;
  final ProgressStore progress;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      api: api,
      playback: playback,
      progress: progress,
      child: MaterialApp(
        title: 'Riff Teller',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        // Testo leggibile anche ingrandito, ma senza rompere i layout.
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(textScaler: mq.textScaler.clamp(maxScaleFactor: 1.3)),
            child: child!,
          );
        },
        home: !AppConfig.isConfigured
            ? const _NotConfigured()
            : progress.welcomeSeen
                ? const HomeScreen()
                : const _FirstLaunch(),
      ),
    );
  }
}

/// Primo avvio: welcome page, poi la home con una dissolvenza.
class _FirstLaunch extends StatelessWidget {
  const _FirstLaunch();

  @override
  Widget build(BuildContext context) => WelcomeScreen(
        onStart: () async {
          await AppScope.of(context).progress.markWelcomeSeen();
          if (!context.mounted) return;
          Navigator.of(context).pushReplacement(PageRouteBuilder(
            transitionDuration: Motion.reduced(context) ? Duration.zero : Motion.slow,
            pageBuilder: (_, _, _) => const HomeScreen(),
            transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
          ));
        },
      );
}

class _NotConfigured extends StatelessWidget {
  const _NotConfigured();
  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(
          child: MessageState(
            icon: Icons.settings_outlined,
            title: 'Configurazione mancante',
            message: 'Avvia l’app con --dart-define-from-file=env/local.json',
          ),
        ),
      );
}
