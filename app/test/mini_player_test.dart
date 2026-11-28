import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riffteller/api/api_client.dart';
import 'package:riffteller/api/models.dart';
import 'package:riffteller/app_scope.dart';
import 'package:riffteller/data/progress_store.dart';
import 'package:riffteller/player/playback_controller.dart';
import 'package:riffteller/ui/nav_controller.dart';
import 'package:riffteller/ui/widgets/mini_player.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('il mini-player sta in fondo allo schermo, non al centro', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final progress = ProgressStore(await SharedPreferences.getInstance());
    final api = ApiClient(baseUrl: 'http://x', token: 't');
    final pb = PlaybackController(api, progress);

    await tester.binding.setSurfaceSize(const Size(375, 812));
    await tester.pumpWidget(AppScope(
      api: api,
      playback: pb,
      progress: progress,
      nav: NavController(),
      child: const MaterialApp(home: Scaffold(body: SizedBox.expand(), bottomNavigationBar: MiniPlayer())),
    ));

    // Nessun racconto: il mini-player non occupa spazio.
    expect(find.byType(Card), findsNothing);
    expect(find.text('Titolo di prova'), findsNothing);

    pb.story = StoryDetail(
      summary: StorySummary.fromJson({
        'id': 'fs-x', 'date': '2026-11-27', 'title': 'Titolo di prova', 'artist': 'Artista',
        'year': 1975, 'durationMs': 60000, 'tags': ['rock'],
      }),
      text: 'Ciao.',
      timing: Timing(durationMs: 1000, words: const [], sentences: const []),
      links: SongLinks(),
    );
    pb.notifyListeners();
    await tester.pumpAndSettle();

    final title = tester.getRect(find.text('Titolo di prova'));
    expect(title.top, greaterThan(812 - 120), reason: 'il titolo deve trovarsi nella fascia bassa dello schermo');
  });
}
