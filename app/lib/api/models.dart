enum StoryType {
  famousSong('famous_song'),
  accaddeOggi('accadde_oggi');

  const StoryType(this.wire);
  final String wire;

  static StoryType parse(String s) => values.firstWhere((t) => t.wire == s);
}

class StorySummary {
  StorySummary({
    required this.id,
    required this.type,
    required this.date,
    required this.title,
    this.monthDay,
    this.artist,
    this.year,
    required this.durationMs,
    required this.tags,
  });

  final String id;
  final StoryType type;
  final DateTime date;
  final String? monthDay;
  final String title;
  final String? artist;
  final int? year;
  final int durationMs;
  final List<String> tags;

  Duration get duration => Duration(milliseconds: durationMs);

  factory StorySummary.fromJson(Map<String, dynamic> j) => StorySummary(
        id: j['id'] as String,
        type: StoryType.parse(j['type'] as String),
        date: DateTime.parse(j['date'] as String),
        monthDay: j['monthDay'] as String?,
        title: j['title'] as String,
        artist: j['artist'] as String?,
        year: (j['year'] as num?)?.toInt(),
        durationMs: (j['durationMs'] as num?)?.toInt() ?? 0,
        tags: ((j['tags'] as List?) ?? const []).cast<String>(),
      );
}

/// Intervallo di testo con tempi in millisecondi; c0..c1 sono indici di
/// carattere (c1 escluso) nel testo del racconto.
class TimedSpan {
  const TimedSpan(this.c0, this.c1, this.start, this.end);
  final int c0;
  final int c1;
  final int start;
  final int end;
}

class TimedSentence extends TimedSpan {
  const TimedSentence(super.c0, super.c1, super.start, super.end, this.w0, this.w1);
  final int w0;
  final int w1;
}

class Timing {
  Timing({required this.durationMs, required this.words, required this.sentences});
  final int durationMs;
  final List<TimedSpan> words;
  final List<TimedSentence> sentences;

  factory Timing.fromJson(Map<String, dynamic> j) => Timing(
        durationMs: (j['durationMs'] as num?)?.toInt() ?? 0,
        words: [
          for (final w in (j['words'] as List? ?? const []))
            TimedSpan(w['c0'], w['c1'], w['s'], w['e']),
        ],
        sentences: [
          for (final s in (j['sentences'] as List? ?? const []))
            TimedSentence(s['c0'], s['c1'], s['s'], s['e'], s['w0'], s['w1']),
        ],
      );

  /// Indice dell'ultimo elemento iniziato entro `ms` (ricerca binaria), -1 se nessuno.
  static int indexAt(List<TimedSpan> spans, int ms) {
    var lo = 0, hi = spans.length - 1, ans = -1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (spans[mid].start <= ms) {
        ans = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return ans;
  }
}

class SongLinks {
  SongLinks({this.apple, this.youtube, this.spotify});
  final String? apple;
  final String? youtube;
  final String? spotify;

  bool get isEmpty => apple == null && youtube == null && spotify == null;

  factory SongLinks.fromJson(Map<String, dynamic>? j) => SongLinks(
        apple: j?['apple'] as String?,
        youtube: j?['youtube'] as String?,
        spotify: j?['spotify'] as String?,
      );
}

class StoryDetail {
  StoryDetail({required this.summary, required this.text, required this.timing, required this.links});
  final StorySummary summary;
  final String text;
  final Timing timing;
  final SongLinks links;

  factory StoryDetail.fromJson(Map<String, dynamic> j) => StoryDetail(
        summary: StorySummary.fromJson(j),
        text: j['text'] as String,
        timing: Timing.fromJson(j['timing'] as Map<String, dynamic>),
        links: SongLinks.fromJson(j['links'] as Map<String, dynamic>?),
      );
}

class StoryPage {
  StoryPage({required this.page, required this.hasMore, required this.items});
  final int page;
  final bool hasMore;
  final List<StorySummary> items;

  factory StoryPage.fromJson(Map<String, dynamic> j) => StoryPage(
        page: (j['page'] as num).toInt(),
        hasMore: j['hasMore'] as bool,
        items: [for (final i in j['items'] as List) StorySummary.fromJson(i)],
      );
}

class TodayInfo {
  TodayInfo({required this.date, required this.isToday, this.episode});
  final DateTime date;
  final bool isToday;
  final StorySummary? episode;

  factory TodayInfo.fromJson(Map<String, dynamic> j) => TodayInfo(
        date: DateTime.parse(j['date'] as String),
        isToday: j['isToday'] as bool? ?? false,
        episode: j['episode'] == null ? null : StorySummary.fromJson(j['episode']),
      );
}
