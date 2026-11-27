import 'package:flutter_test/flutter_test.dart';
import 'package:riffteller/api/models.dart';

void main() {
  final timing = Timing.fromJson({
    'durationMs': 3000,
    'words': [
      {'c0': 0, 'c1': 3, 's': 0, 'e': 400},
      {'c0': 4, 'c1': 8, 's': 450, 'e': 900},
      {'c0': 9, 'c1': 14, 's': 1500, 'e': 2000},
    ],
    'sentences': [
      {'c0': 0, 'c1': 8, 's': 0, 'e': 900, 'w0': 0, 'w1': 1},
      {'c0': 9, 'c1': 14, 's': 1500, 'e': 2000, 'w0': 2, 'w1': 2},
    ],
  });

  test('indexAt trova parola e frase in lettura', () {
    expect(Timing.indexAt(timing.words, -1), -1);
    expect(Timing.indexAt(timing.words, 0), 0);
    expect(Timing.indexAt(timing.words, 600), 1);
    expect(Timing.indexAt(timing.words, 1200), 1);
    expect(Timing.indexAt(timing.words, 5000), 2);
    expect(Timing.indexAt(timing.sentences, 1499), 0);
    expect(Timing.indexAt(timing.sentences, 1500), 1);
  });

  test('StorySummary.fromJson', () {
    final s = StorySummary.fromJson({
      'id': 'fs-x',
      'type': 'famous_song',
      'date': '2026-11-27',
      'title': 'X',
      'artist': 'Y',
      'year': 1975,
      'durationMs': 240000,
      'tags': ['rock'],
    });
    expect(s.type, StoryType.famousSong);
    expect(s.duration, const Duration(minutes: 4));
  });
}
