import 'package:flutter_test/flutter_test.dart';
import 'package:riffteller/api/models.dart';
import 'package:riffteller/data/progress_store.dart';
import 'package:riffteller/ui/format.dart';
import 'package:shared_preferences/shared_preferences.dart';

StorySummary _story(String id, {int durationMs = 240000}) => StorySummary.fromJson({
      'id': id,
      'date': '2026-11-27',
      'title': 'Titolo $id',
      'artist': 'Artista',
      'year': 1975,
      'durationMs': durationMs,
      'tags': ['rock', 'anni 70'],
    });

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
    expect(Timing.indexAt(timing.words, 5000), 2);
    expect(Timing.indexAt(timing.sentences, 1499), 0);
    expect(Timing.indexAt(timing.sentences, 1500), 1);
  });

  test('StorySummary: genere dal primo tag e byline', () {
    final s = _story('fs-x');
    expect(s.genre, 'rock');
    expect(s.byline, 'Artista · 1975');
    expect(s.duration, const Duration(minutes: 4));
  });

  test('Facets.fromJson', () {
    final f = Facets.fromJson({
      'total': 3,
      'decades': [{'decade': 1970, 'count': 2}],
      'genres': [{'genre': 'rock', 'count': 3}],
    });
    expect(f.decades.single.value, 1970);
    expect(f.genres.single.value, 'rock');
  });

  test('formattazione', () {
    expect(formatDuration(const Duration(minutes: 4, seconds: 8)), '4:08');
    expect(formatMinutes(const Duration(minutes: 3, seconds: 40)), '4 min');
    expect(decadeLabel(1970), "Anni '70");
    expect(decadeLabel(2000), 'Anni 2000');
  });

  test('ProgressStore: continua ad ascoltare e persistenza', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = ProgressStore(prefs);
    expect(store.welcomeSeen, isFalse);
    await store.markWelcomeSeen();

    store.save(_story('a'), const Duration(minutes: 1)); // 25%: in corso
    store.save(_story('b'), const Duration(seconds: 2)); // appena iniziato: escluso
    store.save(_story('c'), const Duration(minutes: 4)); // finito: escluso
    expect(store.inProgress.map((p) => p.story.id), ['a']);

    final reloaded = ProgressStore(prefs);
    expect(reloaded.welcomeSeen, isTrue);
    expect(reloaded.of('a')?.position, const Duration(minutes: 1));
  });
}
