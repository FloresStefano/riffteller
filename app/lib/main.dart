import 'package:flutter/material.dart';

import 'api/api_client.dart';
import 'app_scope.dart';
import 'config.dart';
import 'player/playback_controller.dart';
import 'screens/home_shell.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final api = ApiClient();
  runApp(RiffTellerApp(api: api, playback: PlaybackController(api)));
}

class RiffTellerApp extends StatelessWidget {
  const RiffTellerApp({super.key, required this.api, required this.playback});
  final ApiClient api;
  final PlaybackController playback;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      api: api,
      playback: playback,
      child: MaterialApp(
        title: 'Riff Teller',
        debugShowCheckedModeBanner: false,
        theme: RT.theme(),
        home: AppConfig.isConfigured ? const HomeShell() : const _NotConfigured(),
      ),
    );
  }
}

class _NotConfigured extends StatelessWidget {
  const _NotConfigured();
  @override
  Widget build(BuildContext context) => const Scaffold(
        body: GlowBackground(
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'Configurazione mancante.\nAvvia con --dart-define-from-file=env/local.json',
                textAlign: TextAlign.center,
                style: TextStyle(color: RT.textDim),
              ),
            ),
          ),
        ),
      );
}
