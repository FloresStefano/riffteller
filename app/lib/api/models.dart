/// Racconto (una voce) o intervista (più voci).
enum StoryFormat {
  racconto('racconto'),
  intervista('intervista');

  const StoryFormat(this.wire);
  final String wire;

  static StoryFormat parse(String? s) => s == 'intervista' ? intervista : racconto;
}

class StorySummary {
  StorySummary({
    this.format = StoryFormat.racconto,
    required this.id,
    required this.date,
    required this.title,
    this.artist,
    this.artistId,
    this.year,
    this.genre,
    required this.durationMs,
    required this.tags,
  });

  final StoryFormat format;
  final String id;
  final DateTime date;
  final String title;
  final String? artist;
  final String? artistId;
  final int? year;
  final String? genre;
  final int durationMs;
  final List<String> tags;

  Duration get duration => Duration(milliseconds: durationMs);

  bool get isInterview => format == StoryFormat.intervista;

  /// Seme per colori di copertina e poster: lo stesso artista ha gli stessi colori.
  String get paletteSeed => artistId ?? id;

  /// "Queen · 1975"
  String get byline => [artist, if (year != null) '$year'].whereType<String>().join(' · ');

  factory StorySummary.fromJson(Map<String, dynamic> j) {
    final tags = ((j['tags'] as List?) ?? const []).cast<String>();
    return StorySummary(
      format: StoryFormat.parse(j['format'] as String?),
      id: j['id'] as String,
      date: DateTime.parse(j['date'] as String),
      title: j['title'] as String,
      artist: j['artist'] as String?,
      artistId: j['artistId'] as String?,
      year: (j['year'] as num?)?.toInt(),
      genre: (j['genre'] as String?) ?? (tags.isEmpty ? null : tags.first),
      durationMs: (j['durationMs'] as num?)?.toInt() ?? 0,
      tags: tags,
    );
  }

  Map<String, dynamic> toJson() => {
        'format': format.wire,
        'id': id,
        'date': date.toIso8601String().substring(0, 10),
        'title': title,
        'artist': artist,
        'artistId': artistId,
        'year': year,
        'genre': genre,
        'durationMs': durationMs,
        'tags': tags,
      };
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

/// Una fonte usata per scrivere il racconto (mostrata sotto il testo, non letta).
class SourceLink {
  const SourceLink(this.title, this.url);
  final String title;
  final String url;

  String get host => Uri.tryParse(url)?.host.replaceFirst('www.', '') ?? '';

  static SourceLink? fromJson(Object? j) {
    if (j is! Map) return null;
    final title = j['title'], url = j['url'];
    if (title is! String || url is! String || !url.startsWith('https://')) return null;
    return SourceLink(title, url);
  }
}

/// Un personaggio dell'intervista.
class CastMember {
  const CastMember({required this.id, required this.name, this.role});
  final String id;
  final String name;
  final String? role;
}

/// Una battuta: chi parla e dove sta nel testo (indici c0..c1).
class ScriptLine {
  const ScriptLine(this.who, this.c0, this.c1);
  final String who;
  final int c0;
  final int c1;
}

/// Copione di un'intervista, per mostrare chi parla accanto al testo.
class InterviewScript {
  InterviewScript({required this.cast, required this.lines});
  final List<CastMember> cast;
  final List<ScriptLine> lines;

  CastMember? member(String id) => cast.where((c) => c.id == id).firstOrNull;
  int indexOf(String id) => cast.indexWhere((c) => c.id == id);

  static InterviewScript? fromJson(Object? j) {
    if (j is! Map) return null;
    final cast = [
      for (final c in (j['cast'] as List? ?? const []))
        if (c is Map && c['id'] is String && c['name'] is String)
          CastMember(id: c['id'] as String, name: c['name'] as String, role: c['role'] as String?),
    ];
    final lines = [
      for (final l in (j['lines'] as List? ?? const []))
        if (l is Map && l['who'] is String && l['c0'] is num && l['c1'] is num)
          ScriptLine(l['who'] as String, (l['c0'] as num).toInt(), (l['c1'] as num).toInt()),
    ];
    return cast.isEmpty || lines.isEmpty ? null : InterviewScript(cast: cast, lines: lines);
  }
}

class StoryDetail {
  StoryDetail({required this.summary, required this.text, required this.timing, required this.links, this.sources = const [], this.script});
  final StorySummary summary;
  final String text;
  final Timing timing;
  final SongLinks links;
  final List<SourceLink> sources;
  final InterviewScript? script;

  factory StoryDetail.fromJson(Map<String, dynamic> j) => StoryDetail(
        summary: StorySummary.fromJson(j),
        text: j['text'] as String,
        timing: Timing.fromJson(j['timing'] as Map<String, dynamic>),
        links: SongLinks.fromJson(j['links'] as Map<String, dynamic>?),
        sources: [for (final s in (j['sources'] as List? ?? const [])) ?SourceLink.fromJson(s)],
        script: InterviewScript.fromJson(j['script']),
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

class FacetCount<T> {
  const FacetCount(this.value, this.count);
  final T value;
  final int count;
}

class Facets {
  Facets({required this.total, required this.decades, required this.genres});
  final int total;
  final List<FacetCount<int>> decades;
  final List<FacetCount<String>> genres;

  factory Facets.fromJson(Map<String, dynamic> j) => Facets(
        total: (j['total'] as num?)?.toInt() ?? 0,
        decades: [
          for (final d in (j['decades'] as List? ?? const []))
            FacetCount((d['decade'] as num).toInt(), (d['count'] as num).toInt()),
        ],
        genres: [
          for (final g in (j['genres'] as List? ?? const []))
            FacetCount(g['genre'] as String, (g['count'] as num).toInt()),
        ],
      );
}

enum StorySort {
  recent('recent', 'Più recenti'),
  year('year', 'Per anno'),
  title('title', 'Per titolo');

  const StorySort(this.wire, this.label);
  final String wire;
  final String label;
}
