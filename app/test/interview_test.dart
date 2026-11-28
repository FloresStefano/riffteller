import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riffteller/api/models.dart';
import 'package:riffteller/widgets/synced_text.dart';

void main() {
  const text = 'Ciao Dave.\n\nCiao a te!';
  final timing = Timing.fromJson({
    'durationMs': 2000,
    'words': [
      {'c0': 0, 'c1': 4, 's': 0, 'e': 300},
      {'c0': 5, 'c1': 10, 's': 300, 'e': 800},
      {'c0': 12, 'c1': 16, 's': 900, 'e': 1200},
      {'c0': 17, 'c1': 18, 's': 1200, 'e': 1300},
      {'c0': 19, 'c1': 22, 's': 1300, 'e': 1600},
    ],
    'sentences': [
      {'c0': 0, 'c1': 10, 's': 0, 'e': 800, 'w0': 0, 'w1': 1},
      {'c0': 12, 'c1': 22, 's': 900, 'e': 1600, 'w0': 2, 'w1': 4},
    ],
  });

  test('StoryDetail: formato intervista e copione', () {
    final d = StoryDetail.fromJson({
      'id': 'iv-x', 'format': 'intervista', 'date': '2026-11-28', 'title': 'X', 'durationMs': 2000, 'tags': ['rock'],
      'text': text,
      'timing': <String, dynamic>{'durationMs': 2000, 'words': [], 'sentences': []},
      'links': <String, dynamic>{},
      'script': {
        'cast': [{'id': 'A', 'name': 'Anna', 'role': 'conduttrice'}, {'id': 'D', 'name': 'Dave'}, {'id': 1}],
        'lines': [{'who': 'A', 'c0': 0, 'c1': 10}, {'who': 'D', 'c0': 12, 'c1': 22}],
      },
    });
    expect(d.summary.isInterview, isTrue);
    expect(d.script!.cast.length, 2);
    expect(d.script!.member('D')!.name, 'Dave');
    expect(d.script!.indexOf('D'), 1);
    expect(StorySummary.fromJson({'id': 'a', 'date': '2026-01-01', 'title': 't', 'durationMs': 1, 'tags': []}).format, StoryFormat.racconto);
  });

  testWidgets('SyncedText mostra le etichette di chi parla', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SyncedText(
          text: text,
          timing: timing,
          position: ValueNotifier(Duration.zero),
          onSeek: (_) {},
          labels: const {0: Text('ANNA'), 1: Text('DAVE')},
        ),
      ),
    ));
    await tester.pump();
    expect(find.text('ANNA'), findsOneWidget);
    expect(find.text('DAVE'), findsOneWidget);
    expect(tester.getTopLeft(find.text('ANNA')).dy, lessThan(tester.getTopLeft(find.text('DAVE')).dy));
  });
}
