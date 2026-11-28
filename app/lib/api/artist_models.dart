import 'models.dart';

class ArtistSummary {
  ArtistSummary({
    required this.id,
    required this.name,
    required this.storyCount,
    this.firstYear,
    this.lastYear,
    this.genre,
    this.kind,
    this.origin,
    this.formedYear,
    this.hasCard = false,
  });

  final String id;
  final String name;
  final int storyCount;
  final int? firstYear;
  final int? lastYear;
  final String? genre;
  final String? kind;
  final String? origin;
  final int? formedYear;
  final bool hasCard;

  String get storiesLabel => storyCount == 1 ? '1 storia' : '$storyCount storie';

  factory ArtistSummary.fromJson(Map<String, dynamic> j) => ArtistSummary(
        id: j['id'] as String,
        name: j['name'] as String,
        storyCount: (j['storyCount'] as num?)?.toInt() ?? 0,
        firstYear: (j['firstYear'] as num?)?.toInt(),
        lastYear: (j['lastYear'] as num?)?.toInt(),
        genre: j['genre'] as String?,
        kind: j['kind'] as String?,
        origin: j['origin'] as String?,
        formedYear: (j['formedYear'] as num?)?.toInt(),
        hasCard: j['hasCard'] as bool? ?? false,
      );
}

class Member {
  Member({required this.name, this.role, this.from, this.to, this.period});
  final String name;
  final String? role;
  final int? from;
  final int? to;

  /// Periodi scritti a mano per chi è entrato e uscito più volte (es. "1969–1973, dal 1992").
  final String? period;

  bool get current => to == null;
  String get years => period ?? (from == null ? '' : (to == null ? 'dal $from' : (from == to ? '$from' : '$from–$to')));

  factory Member.fromJson(Map<String, dynamic> j) => Member(
        name: j['name'] as String,
        role: j['role'] as String?,
        from: (j['from'] as num?)?.toInt(),
        to: (j['to'] as num?)?.toInt(),
        period: j['period'] as String?,
      );
}

enum EventKind {
  album('Album'),
  concerto('Concerto'),
  formazione('Formazione'),
  premio('Premio'),
  altro('Evento');

  const EventKind(this.label);
  final String label;

  static EventKind parse(String? s) => values.firstWhere((k) => k.name == s, orElse: () => altro);
}

class ArtistEvent {
  ArtistEvent({required this.year, this.month, this.day, required this.kind, required this.title, this.description, this.artistId, this.artist});
  final int year;
  final int? month;
  final int? day;
  final EventKind kind;
  final String title;
  final String? description;
  final String? artistId;
  final String? artist;

  factory ArtistEvent.fromJson(Map<String, dynamic> j) => ArtistEvent(
        year: (j['year'] as num).toInt(),
        month: (j['month'] as num?)?.toInt(),
        day: (j['day'] as num?)?.toInt(),
        kind: EventKind.parse(j['kind'] as String?),
        title: j['title'] as String,
        description: j['description'] as String?,
        artistId: j['artistId'] as String?,
        artist: j['artist'] as String?,
      );
}

class ArtistDetail {
  ArtistDetail({
    required this.summary,
    this.endedYear,
    required this.genres,
    this.about,
    required this.members,
    required this.events,
    required this.stories,
  });

  final ArtistSummary summary;
  final int? endedYear;
  final List<String> genres;
  final String? about;
  final List<Member> members;
  final List<ArtistEvent> events;
  final List<StorySummary> stories;

  String? get activity {
    final from = summary.formedYear;
    if (from == null) return null;
    return endedYear == null ? 'dal $from' : '$from–$endedYear';
  }

  factory ArtistDetail.fromJson(Map<String, dynamic> j) => ArtistDetail(
        summary: ArtistSummary.fromJson(j),
        endedYear: (j['endedYear'] as num?)?.toInt(),
        genres: ((j['genres'] as List?) ?? const []).cast<String>(),
        about: j['summary'] as String?,
        members: [for (final m in (j['members'] as List? ?? const [])) Member.fromJson(m)],
        events: [for (final e in (j['events'] as List? ?? const [])) ArtistEvent.fromJson(e)],
        stories: [for (final s in (j['stories'] as List? ?? const [])) StorySummary.fromJson(s)],
      );
}

/// Una tappa della linea del tempo: un racconto o un evento.
class TimelineItem {
  TimelineItem.story(this.story)
      : event = null,
        year = story!.year ?? 0,
        artistId = story.artistId;
  TimelineItem.event(this.event)
      : story = null,
        year = event!.year,
        artistId = event.artistId;

  final StorySummary? story;
  final ArtistEvent? event;
  final int year;
  final String? artistId;

  bool get isStory => story != null;

  static TimelineItem fromJson(Map<String, dynamic> j) => j['type'] == 'story'
      ? TimelineItem.story(StorySummary.fromJson(j['story'] as Map<String, dynamic>))
      : TimelineItem.event(ArtistEvent.fromJson(j));
}

class DecadeCount {
  const DecadeCount(this.decade, this.stories, this.events);
  final int decade;
  final int stories;
  final int events;
  int get total => stories + events;
}

class Timeline {
  Timeline({required this.decades, required this.items});
  final List<DecadeCount> decades;
  final List<TimelineItem> items;

  factory Timeline.fromJson(Map<String, dynamic> j) => Timeline(
        decades: [
          for (final d in (j['decades'] as List? ?? const []))
            DecadeCount((d['decade'] as num).toInt(), (d['stories'] as num).toInt(), (d['events'] as num).toInt()),
        ],
        items: [for (final i in (j['items'] as List? ?? const [])) TimelineItem.fromJson(i)],
      );
}
