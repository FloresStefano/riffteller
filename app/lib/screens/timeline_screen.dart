import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../app_scope.dart';
import '../ui/app_theme.dart';
import '../ui/format.dart';
import '../ui/tokens.dart';
import '../ui/widgets/brand.dart';
import '../ui/widgets/metal.dart';
import '../ui/widgets/skeleton.dart';
import '../ui/widgets/states.dart';
import '../ui/widgets/story_cards.dart';

const _months = [
  'gen',
  'feb',
  'mar',
  'apr',
  'mag',
  'giu',
  'lug',
  'ago',
  'set',
  'ott',
  'nov',
  'dic',
];
const _maxPerYear = 3;

/// Linea del tempo a due livelli: in alto i decenni (con barrette di densità),
/// sotto gli anni del decennio scelto. Senza filtro mostra solo i racconti; con
/// 1-2 artisti anche album, concerti, cambi di formazione e premi.
class TimelineScreen extends StatefulWidget {
  const TimelineScreen({super.key});
  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends State<TimelineScreen>
    with AutomaticKeepAliveClientMixin {
  List<String> _selected = const [];
  Future<Timeline>? _future;
  Future<List<ArtistSummary>>? _artists;
  int? _decade;
  final _expanded = <int>{};
  int _seenRequest = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = AppScope.of(context);
    _artists ??= scope.api.artists();
    if (_future == null) _load();
    scope.nav.removeListener(_onNav);
    scope.nav.addListener(_onNav);
  }

  @override
  void deactivate() {
    AppScope.of(context).nav.removeListener(_onNav);
    super.deactivate();
  }

  void _onNav() {
    final nav = AppScope.of(context).nav;
    if (nav.timelineRequest != _seenRequest) {
      _seenRequest = nav.timelineRequest;
      _select(nav.timelineArtists);
    }
  }

  void _load() {
    setState(() {
      _future = AppScope.of(context).api.timeline(artists: _selected);
      _decade = null;
      _expanded.clear();
    });
  }

  void _select(List<String> ids) {
    _selected = ids.take(2).toList();
    _load();
  }

  Future<void> _pickArtists() async {
    final all = await _artists;
    if (!mounted || all == null) return;
    final result = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ArtistPicker(artists: all, initial: _selected),
    );
    if (result != null) _select(result);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final width = MediaQuery.sizeOf(context).width;
    final side = math.max(Space.l, (width - Space.maxContent) / 2);
    final pad = EdgeInsets.symmetric(horizontal: side);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<ArtistSummary>>(
          future: _artists,
          builder: (context, artistsSnap) {
            final names = {
              for (final a in artistsSnap.data ?? const <ArtistSummary>[])
                a.id: a.name,
            };
            return FutureBuilder<Timeline>(
              future: _future,
              builder: (context, snap) {
                final t = snap.data;
                final decades = t == null
                    ? const <DecadeCount>[]
                    : _fillDecades(t.decades);
                final decade =
                    _decade ??
                    (decades.firstWhere(
                      (d) => d.total > 0,
                      orElse: () => const DecadeCount(0, 0, 0),
                    )).decade;
                return CustomScrollView(
                  slivers: [
                    SliverPersistentHeader(pinned: true, delegate: BrandBarDelegate(inset: side)),
                    SliverPadding(
                      padding: pad.copyWith(top: micBadgeOverhang + Space.m),
                      sliver: SliverToBoxAdapter(
                        child: _header(context, names),
                      ),
                    ),
                    if (snap.hasError)
                      SliverToBoxAdapter(
                        child: MessageState.error(
                          message: friendlyError(snap.error!),
                          onRetry: _load,
                        ),
                      )
                    else if (t == null)
                      SliverPadding(
                        padding: pad.copyWith(top: Space.l),
                        sliver: const SliverToBoxAdapter(
                          child: Shimmer(
                            child: Column(
                              children: [
                                SkeletonBox(height: 72, radius: 12),
                                SizedBox(height: Space.l),
                                SkeletonBox(height: 60, radius: 12),
                                SizedBox(height: Space.xs),
                                SkeletonBox(height: 60, radius: 12),
                              ],
                            ),
                          ),
                        ),
                      )
                    else if (t.items.isEmpty)
                      const SliverToBoxAdapter(
                        child: MessageState(
                          icon: Icons.timeline_rounded,
                          title: 'La linea del tempo è vuota',
                          message: 'Le tappe compaiono qui con le canzoni raccontate.',
                        ),
                      )
                    else ...[
                      SliverToBoxAdapter(
                        child: _DecadeStrip(
                          decades: decades,
                          selected: decade,
                          padding: pad,
                          onSelect: (d) => setState(() {
                            _decade = d;
                            _expanded.clear();
                          }),
                        ),
                      ),
                      SliverPadding(
                        padding: pad.copyWith(top: Space.l, bottom: 140),
                        sliver: SliverList.list(
                          children: _years(context, t, decade, names, width),
                        ),
                      ),
                    ],
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  /// Tutti i decenni dal primo all'ultimo, anche quelli vuoti, per una striscia continua.
  List<DecadeCount> _fillDecades(List<DecadeCount> ds) {
    if (ds.isEmpty) return ds;
    final byDecade = {for (final d in ds) d.decade: d};
    return [
      for (var d = ds.first.decade; d <= ds.last.decade; d += 10)
        byDecade[d] ?? DecadeCount(d, 0, 0),
    ];
  }

  Color? _accent(String? artistId) {
    if (_selected.length < 2 || artistId == null) return null;
    return artistId == _selected[0] ? AppColors.compareA : AppColors.compareB;
  }

  Widget _header(BuildContext context, Map<String, String> names) {
    final hint = _selected.isEmpty
        ? 'Tutte le canzoni raccontate, anno per anno. Scegli uno o due artisti per vedere anche album, concerti e cambi di formazione.'
        : _selected.length == 1
        ? 'La storia di ${names[_selected[0]] ?? _selected[0]}: canzoni raccontate e tappe principali.'
        : 'Confronto: che cosa facevano negli stessi anni.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MetalText('Linea del tempo', style: AppText.display(context)),
        const SizedBox(height: Space.xs),
        Text(
          hint,
          style: Theme.of(context).textTheme.bodyLarge
              ?.copyWith(color: AppColors.textMuted),
        ),
        const SizedBox(height: Space.m),
        Wrap(
          spacing: Space.xs,
          runSpacing: Space.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (var i = 0; i < _selected.length; i++)
              InputChip(
                avatar: _selected.length == 2
                    ? CircleAvatar(
                        radius: 6,
                        backgroundColor: i == 0
                            ? AppColors.compareA
                            : AppColors.compareB,
                      )
                    : null,
                label: Text(names[_selected[i]] ?? _selected[i]),
                onDeleted: () => _select([..._selected]..removeAt(i)),
                deleteButtonTooltipMessage:
                    'Togli ${names[_selected[i]] ?? ''}',
              ),
            if (_selected.length < 2)
              ActionChip(
                avatar: Icon(
                  _selected.isEmpty
                      ? Icons.person_search_rounded
                      : Icons.compare_arrows_rounded,
                  size: 18,
                  color: AppColors.amber,
                ),
                label: Text(
                  _selected.isEmpty ? 'Scegli un artista' : 'Confronta con…',
                ),
                onPressed: _pickArtists,
              ),
            if (_selected.isNotEmpty)
              TextButton(
                onPressed: () => _select(const []),
                child: const Text('Tutti'),
              ),
          ],
        ),
      ],
    );
  }

  List<Widget> _years(
    BuildContext context,
    Timeline t,
    int decade,
    Map<String, String> names,
    double width,
  ) {
    final inDecade = t.items
        .where((i) => i.year >= decade && i.year < decade + 10)
        .toList();
    if (inDecade.isEmpty) {
      return [
        MessageState(
          icon: Icons.hourglass_empty_rounded,
          title: 'Nessuna tappa negli ${decadeLabel(decade).toLowerCase()}',
          message: 'Scegli un altro decennio dalla striscia qui sopra.',
          compact: true,
        ),
      ];
    }
    final byYear = <int, List<TimelineItem>>{};
    for (final i in inDecade) {
      byYear.putIfAbsent(i.year, () => []).add(i);
    }
    final compareWide = _selected.length == 2 && width >= 760;
    return [
      if (compareWide)
        Padding(
          padding: const EdgeInsets.only(left: 76, bottom: Space.s),
          child: Row(
            children: [
              for (final (i, id) in _selected.indexed)
                Expanded(
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 5,
                        backgroundColor: i == 0
                            ? AppColors.compareA
                            : AppColors.compareB,
                      ),
                      const SizedBox(width: Space.xs),
                      Text(
                        names[id] ?? id,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      for (final e in byYear.entries)
        _YearBlock(
          year: e.key,
          child: compareWide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final id in _selected)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: Space.s),
                          child: _itemsColumn(
                            e.key,
                            e.value.where((i) => i.artistId == id).toList(),
                          ),
                        ),
                      ),
                  ],
                )
              : _itemsColumn(e.key, e.value),
        ),
    ];
  }

  Widget _itemsColumn(int year, List<TimelineItem> items) {
    final expanded = _expanded.contains(year);
    final visible = expanded || items.length <= _maxPerYear
        ? items
        : items.take(_maxPerYear).toList();
    final showArtist = _selected.length != 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final it in visible)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.xs),
            child: it.isStory
                ? StoryRow(
                    story: it.story!,
                    showArtist: showArtist,
                    accent: _accent(it.artistId),
                  )
                : EventTile(
                    event: it.event!,
                    showArtist: showArtist,
                    accent: _accent(it.artistId),
                  ),
          ),
        if (!expanded && items.length > _maxPerYear)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _expanded.add(year)),
              child: Text('Altre ${items.length - _maxPerYear}'),
            ),
          ),
      ],
    );
  }
}

/// Un anno: etichetta grande a sinistra, filo verticale, tappe a destra.
class _YearBlock extends StatelessWidget {
  const _YearBlock({required this.year, required this.child});
  final int year;
  final Widget child;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 56,
          child: Padding(
            padding: const EdgeInsets.only(top: Space.xs),
            child: Text(
              '$year',
              style: AppText.title(context).copyWith(color: AppColors.gold),
            ),
          ),
        ),
        SizedBox(
          width: 20,
          child: Column(
            children: [
              const SizedBox(height: Space.s),
              Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.amber,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.amber.withValues(alpha: 0.6),
                      blurRadius: 10,
                    ),
                  ],
                ),
              ),
              Expanded(child: Container(width: 2, color: AppColors.outline)),
            ],
          ),
        ),
        const SizedBox(width: Space.s),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: Space.m),
            child: child,
          ),
        ),
      ],
    ),
  );
}

/// Striscia dei decenni con barrette proporzionali al numero di tappe.
class _DecadeStrip extends StatelessWidget {
  const _DecadeStrip({
    required this.decades,
    required this.selected,
    required this.onSelect,
    required this.padding,
  });
  final List<DecadeCount> decades;
  final int selected;
  final ValueChanged<int> onSelect;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final maxTotal = decades.fold<int>(1, (m, d) => math.max(m, d.total));
    return Padding(
      padding: const EdgeInsets.only(top: Space.l),
      child: SizedBox(
        height: 92,
        child: ListView.separated(
          padding: padding,
          scrollDirection: Axis.horizontal,
          itemCount: decades.length,
          separatorBuilder: (_, _) => const SizedBox(width: Space.xs),
          itemBuilder: (context, i) {
            final d = decades[i];
            final on = d.decade == selected;
            final empty = d.total == 0;
            final label = d.decade >= 2000
                ? '${d.decade}'
                : "'${(d.decade % 100).toString().padLeft(2, '0')}";
            return Semantics(
              button: true,
              selected: on,
              label:
                  '${decadeLabel(d.decade)}: ${d.stories} storie${d.events > 0 ? ', ${d.events} eventi' : ''}',
              child: InkWell(
                onTap: empty ? null : () => onSelect(d.decade),
                borderRadius: Radii.chipBr,
                child: AnimatedContainer(
                  duration: Motion.fast,
                  width: 64,
                  padding: const EdgeInsets.fromLTRB(
                    Space.xs,
                    Space.xs,
                    Space.xs,
                    Space.xs,
                  ),
                  decoration: BoxDecoration(
                    color: on
                        ? AppColors.amber.withValues(alpha: 0.14)
                        : AppColors.surface1,
                    borderRadius: Radii.chipBr,
                    border: Border.all(
                      color: on ? AppColors.amber : AppColors.outline,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: FractionallySizedBox(
                            heightFactor: empty
                                ? 0.04
                                : 0.15 + 0.85 * d.total / maxTotal,
                            child: Container(
                              width: 14,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(3),
                                gradient: empty
                                    ? null
                                    : const LinearGradient(
                                        begin: Alignment.bottomCenter,
                                        end: Alignment.topCenter,
                                        colors: [
                                          AppColors.gold,
                                          AppColors.amber,
                                        ],
                                      ),
                                color: empty ? AppColors.surface3 : null,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: Space.xxs),
                      Text(
                        label,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: on
                              ? AppColors.amber
                              : (empty ? AppColors.textFaint : AppColors.text),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Un evento (album, concerto, formazione, premio): da leggere, non da ascoltare.
class EventTile extends StatelessWidget {
  const EventTile({
    super.key,
    required this.event,
    this.showArtist = true,
    this.accent,
  });
  final ArtistEvent event;
  final bool showArtist;
  final Color? accent;

  static IconData iconFor(EventKind k) => switch (k) {
    EventKind.album => Icons.album_rounded,
    EventKind.concerto => Icons.stadium_rounded,
    EventKind.formazione => Icons.groups_rounded,
    EventKind.premio => Icons.emoji_events_rounded,
    EventKind.altro => Icons.bolt_rounded,
  };

  String get _when => [
    if (event.day != null && event.month != null)
      '${event.day} ${_months[event.month! - 1]}'
    else if (event.month != null)
      _months[event.month! - 1],
    '${event.year}',
  ].join(' ');

  void _open(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(iconFor(event.kind), color: AppColors.gold, size: 20),
                  const SizedBox(width: Space.xs),
                  Text(
                    '${event.kind.label.toUpperCase()} · $_when',
                    style: AppText.overline(context),
                  ),
                ],
              ),
              const SizedBox(height: Space.s),
              Text(event.title, style: AppText.headline(context)),
              if (event.artist != null) ...[
                const SizedBox(height: Space.xxs),
                Text(
                  event.artist!,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
              if (event.description != null) ...[
                const SizedBox(height: Space.m),
                Text(
                  event.description!,
                  style: Theme.of(context).textTheme.bodyLarge
                      ?.copyWith(height: 1.6),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sub = [
      _when,
      if (showArtist && event.artist != null) event.artist!,
    ].join(' · ');
    return Semantics(
      button: true,
      label: '${event.kind.label}: ${event.title}, $sub',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => _open(context),
        borderRadius: Radii.chipBr,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: Radii.chipBr,
            color: AppColors.surface1.withValues(alpha: 0.5),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 3,
                  color: accent ?? AppColors.gold.withValues(alpha: 0.5),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Space.s,
                      vertical: Space.xs,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          iconFor(event.kind),
                          size: 18,
                          color: AppColors.gold,
                        ),
                        const SizedBox(width: Space.s),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                event.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(color: AppColors.text),
                              ),
                              Text(
                                sub,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        if (event.description != null)
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: AppColors.textFaint,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Scelta di 1 o 2 artisti per la linea del tempo.
class _ArtistPicker extends StatefulWidget {
  const _ArtistPicker({required this.artists, required this.initial});
  final List<ArtistSummary> artists;
  final List<String> initial;

  @override
  State<_ArtistPicker> createState() => _ArtistPickerState();
}

class _ArtistPickerState extends State<_ArtistPicker> {
  late final _sel = [...widget.initial];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.75,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.xs),
              child: Text(
                'Scegli fino a 2 artisti',
                style: AppText.title(context),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.l),
              child: Text(
                'Con due artisti li vedi a confronto, anno per anno.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            const SizedBox(height: Space.s),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final a in widget.artists)
                    CheckboxListTile(
                      value: _sel.contains(a.id),
                      onChanged: !_sel.contains(a.id) && _sel.length >= 2
                          ? null
                          : (v) => setState(
                              () => v == true
                                  ? _sel.add(a.id)
                                  : _sel.remove(a.id),
                            ),
                      secondary: ArtistPoster(
                        artistId: a.id,
                        name: a.name,
                        size: 40,
                      ),
                      title: Text(a.name),
                      subtitle: Text(a.storiesLabel),
                      activeColor: AppColors.amber,
                      checkColor: AppColors.onAmber,
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.l,
                Space.s,
                Space.l,
                Space.m,
              ),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(_sel),
                  child: Text(_sel.isEmpty ? 'Mostra tutti' : 'Mostra'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
