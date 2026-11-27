import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../app_scope.dart';
import '../ui/app_theme.dart';
import '../ui/format.dart';
import '../ui/tokens.dart';
import '../ui/widgets/mini_player.dart';
import '../ui/widgets/skeleton.dart';
import '../ui/widgets/states.dart';
import '../ui/widgets/story_cards.dart';
import '../ui/nav.dart';
import 'welcome_screen.dart';

/// Home di Famous Song: in evidenza, continua ad ascoltare, filtri per
/// decennio e genere, ricerca e catalogo a griglia con caricamento a pagine.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _search = TextEditingController();
  Timer? _debounce;

  // filtri
  String _q = '';
  int? _decade;
  String? _genre;
  StorySort _sort = StorySort.recent;

  // catalogo
  final _items = <StorySummary>[];
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  Object? _error;
  int _gen = 0;

  // in evidenza e filtri disponibili
  StorySummary? _featured;
  bool _featuredLoaded = false;
  Facets? _facets;

  bool get _filtering => _q.isNotEmpty || _decade != null || _genre != null;

  ApiClient get _api => AppScope.of(context).api;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_page == 0 && !_loading && _error == null && _items.isEmpty) _refresh();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    _resetCatalog();
    await Future.wait([_loadMore(), _loadHeader()]);
  }

  Future<void> _loadHeader() async {
    try {
      final results = await Future.wait([_api.facets(), _api.stories(sort: StorySort.recent)]);
      if (!mounted) return;
      setState(() {
        _facets = results[0] as Facets;
        final first = (results[1] as StoryPage).items;
        _featured = first.isEmpty ? null : first.first;
        _featuredLoaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _featuredLoaded = true); // l'errore lo mostra già il catalogo
    }
  }

  void _resetCatalog() {
    setState(() {
      _items.clear();
      _page = 0;
      _hasMore = true;
      _error = null;
      _loading = false;
      _gen++;
    });
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    final gen = _gen;
    setState(() => _loading = true);
    try {
      final p = await _api.stories(q: _q, page: _page + 1, decade: _decade, genre: _genre, sort: _sort);
      if (gen != _gen || !mounted) return;
      setState(() {
        _items.addAll(p.items);
        _page = p.page;
        _hasMore = p.hasMore;
      });
    } catch (e) {
      if (gen == _gen && mounted) setState(() => _error = e);
    } finally {
      if (gen == _gen && mounted) setState(() => _loading = false);
    }
  }

  void _apply({String? q, int? decade, String? genre, StorySort? sort, bool clearDecade = false, bool clearGenre = false}) {
    setState(() {
      if (q != null) _q = q;
      if (clearDecade) _decade = null;
      if (decade != null) _decade = decade;
      if (clearGenre) _genre = null;
      if (genre != null) _genre = genre;
      if (sort != null) _sort = sort;
    });
    _resetCatalog();
    _loadMore();
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _apply(q: v.trim()));
  }

  void _clearAll() {
    _search.clear();
    setState(() {
      _q = '';
      _decade = null;
      _genre = null;
    });
    _resetCatalog();
    _loadMore();
  }

  void _playFeatured(StorySummary s) => openStory(context, s, autoplay: true, heroTag: 'featured-${s.id}');

  void _openAbout() {
    Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (ctx) => WelcomeScreen(onStart: () => Navigator.of(ctx).pop(), ctaLabel: 'Torna ai racconti'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final side = math.max(Space.l, (width - Space.maxContent) / 2);
    final pad = EdgeInsets.symmetric(horizontal: side);
    final progress = AppScope.of(context).progress;

    return Scaffold(
      extendBody: true,
      bottomNavigationBar: const MiniPlayer(),
      body: SafeArea(
        bottom: false,
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.extentAfter < 600) _loadMore();
            return false;
          },
          child: RefreshIndicator(
            color: AppColors.amber,
            backgroundColor: AppColors.surface2,
            onRefresh: _refresh,
            child: CustomScrollView(
              slivers: [
                SliverPadding(padding: pad, sliver: SliverToBoxAdapter(child: _Header(onAbout: _openAbout))),
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _SearchHeader(
                    padding: pad,
                    child: _SearchField(controller: _search, onChanged: _onSearch, onClear: () {
                      _search.clear();
                      _apply(q: '');
                    }),
                  ),
                ),
                if (!_filtering) ...[
                  SliverPadding(
                    padding: pad,
                    sliver: SliverToBoxAdapter(child: _featuredSection()),
                  ),
                  ListenableBuilder(
                    listenable: progress,
                    builder: (context, _) {
                      final items = progress.inProgress;
                      if (items.isEmpty) return const SliverToBoxAdapter(child: SizedBox.shrink());
                      return SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(padding: pad, child: const _SectionTitle('Continua ad ascoltare')),
                            SizedBox(
                              height: 86,
                              child: ListView.separated(
                                padding: pad,
                                scrollDirection: Axis.horizontal,
                                itemCount: items.length,
                                separatorBuilder: (_, _) => const SizedBox(width: Space.s),
                                itemBuilder: (_, i) => ContinueCard(progress: items[i]),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
                if (_facets != null && _facets!.total > 0)
                  SliverToBoxAdapter(child: _filters(pad)),
                SliverPadding(padding: pad, sliver: SliverToBoxAdapter(child: _catalogHeader())),
                SliverPadding(
                  padding: pad.copyWith(bottom: 140),
                  sliver: ListenableBuilder(listenable: progress, builder: (context, _) => _grid()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _featuredSection() {
    if (_featuredLoaded && _featured == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('In evidenza'),
        AnimatedSwitcher(
          duration: Motion.medium,
          child: _featured == null
              ? const Shimmer(child: FeaturedSkeleton())
              : FeaturedCard(key: ValueKey(_featured!.id), story: _featured!, onPlay: () => _playFeatured(_featured!)),
        ),
      ],
    );
  }

  Widget _filters(EdgeInsets pad) {
    final f = _facets!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: pad, child: const _SectionTitle('Esplora')),
        if (f.decades.length > 1)
          _ChipRow(
            padding: pad,
            children: [
              for (final d in f.decades)
                _FilterChip(
                  label: decadeLabel(d.value),
                  count: d.count,
                  selected: _decade == d.value,
                  onTap: () => _decade == d.value ? _apply(clearDecade: true) : _apply(decade: d.value),
                ),
            ],
          ),
        if (f.genres.length > 1) ...[
          const SizedBox(height: Space.xs),
          _ChipRow(
            padding: pad,
            children: [
              for (final g in f.genres)
                _FilterChip(
                  label: capitalize(g.value),
                  count: g.count,
                  selected: _genre == g.value,
                  onTap: () => _genre == g.value ? _apply(clearGenre: true) : _apply(genre: g.value),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _catalogHeader() {
    final parts = [
      if (_q.isNotEmpty) '“$_q”',
      if (_decade != null) decadeLabel(_decade!),
      if (_genre != null) capitalize(_genre!),
    ];
    final title = _filtering ? 'Risultati' : 'Tutti i racconti';
    return Padding(
      padding: const EdgeInsets.only(top: Space.xxl, bottom: Space.s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: AppText.title(context))),
              PopupMenuButton<StorySort>(
                tooltip: 'Ordina',
                initialValue: _sort,
                onSelected: (s) => _apply(sort: s),
                itemBuilder: (_) => [
                  for (final s in StorySort.values)
                    CheckedPopupMenuItem(value: s, checked: s == _sort, child: Text(s.label)),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.xs, vertical: Space.s),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.swap_vert_rounded, size: 18, color: AppColors.textMuted),
                      const SizedBox(width: Space.xxs),
                      Text(_sort.label, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: AppColors.textMuted)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (_filtering)
            Row(
              children: [
                Expanded(
                  child: Text(parts.join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium),
                ),
                TextButton(onPressed: _clearAll, child: const Text('Azzera filtri')),
              ],
            ),
        ],
      ),
    );
  }

  Widget _grid() {
    if (_error != null && _items.isEmpty) {
      return SliverToBoxAdapter(
        child: MessageState.error(message: friendlyError(_error!), onRetry: _refresh),
      );
    }
    if (!_loading && _items.isEmpty) {
      return SliverToBoxAdapter(
        child: _filtering
            ? MessageState(
                icon: Icons.search_off_rounded,
                title: 'Nessun racconto trovato',
                message: 'Prova con un altro titolo, un altro artista o togli qualche filtro.',
                actionLabel: 'Azzera filtri',
                onAction: _clearAll,
              )
            : const MessageState(
                icon: Icons.album_outlined,
                title: 'Il primo disco sta per girare',
                message: 'Non ci sono ancora racconti pubblicati. Torna presto.',
              ),
      );
    }
    return SliverLayoutBuilder(
      builder: (context, c) {
        final cols = math.max(2, (c.crossAxisExtent / 210).floor());
        const gap = Space.m;
        final w = (c.crossAxisExtent - gap * (cols - 1)) / cols;
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        // copertina + titolo (2 righe) + artista + durata
        final extent = w + 8 + 112 * textScale;
        final showSkeletons = _loading && _items.isEmpty;
        final count = showSkeletons ? cols * 2 : _items.length + (_loading || (_error != null) ? 1 : 0);
        return SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: gap,
            mainAxisSpacing: Space.l,
            mainAxisExtent: extent,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, i) {
              if (showSkeletons) return const Shimmer(child: StoryCardSkeleton());
              if (i >= _items.length) {
                return _error != null
                    ? Center(child: TextButton(onPressed: _loadMore, child: const Text('Riprova')))
                    : const Shimmer(child: StoryCardSkeleton());
              }
              final s = _items[i];
              final p = AppScope.of(context).progress.of(s.id);
              return StoryCard(story: s, progress: p != null && p.fraction > 0.03 && p.fraction < 0.95 ? p : null);
            },
            childCount: count,
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onAbout});
  final VoidCallback onAbout;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: Space.s, bottom: Space.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Semantics(header: true, child: Text('Riff Teller', style: AppText.brand(22))),
              const Spacer(),
              IconButton(
                onPressed: onAbout,
                icon: const Icon(Icons.info_outline_rounded, color: AppColors.textMuted),
                tooltip: 'Cos’è Riff Teller',
              ),
            ],
          ),
          const SizedBox(height: Space.l),
          Text('FAMOUS SONG', style: AppText.overline(context)),
          const SizedBox(height: Space.xs),
          Text('Le storie dietro le canzoni', style: AppText.display(context)),
          const SizedBox(height: Space.xs),
          Text('Come sono nate, che cosa raccontano, perché sono diventate leggenda.',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: AppColors.textMuted)),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: Space.xxl, bottom: Space.s),
        child: Semantics(header: true, child: Text(text, style: AppText.title(context))),
      );
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged, required this.onClear});
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, v, _) => TextField(
          controller: controller,
          onChanged: onChanged,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Cerca un titolo o un artista',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: v.text.isEmpty
                ? null
                : IconButton(onPressed: onClear, icon: const Icon(Icons.close_rounded), tooltip: 'Cancella ricerca'),
          ),
        ),
      );
}

/// Barra di ricerca che resta in alto durante lo scorrimento.
class _SearchHeader extends SliverPersistentHeaderDelegate {
  _SearchHeader({required this.child, required this.padding});
  final Widget child;
  final EdgeInsets padding;

  @override
  double get minExtent => 72;
  @override
  double get maxExtent => 72;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return AnimatedContainer(
      duration: Motion.fast,
      decoration: BoxDecoration(
        color: overlapsContent || shrinkOffset > 0 ? AppColors.bg.withValues(alpha: 0.96) : AppColors.bg,
        border: Border(bottom: BorderSide(color: overlapsContent ? AppColors.outline : Colors.transparent)),
      ),
      padding: padding.copyWith(top: Space.xs, bottom: Space.xs),
      alignment: Alignment.center,
      child: child,
    );
  }

  @override
  bool shouldRebuild(_SearchHeader old) => old.child != child || old.padding != padding;
}

class _ChipRow extends StatelessWidget {
  const _ChipRow({required this.children, required this.padding});
  final List<Widget> children;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 44,
        child: ListView.separated(
          padding: padding,
          scrollDirection: Axis.horizontal,
          itemCount: children.length,
          separatorBuilder: (_, _) => const SizedBox(width: Space.xs),
          itemBuilder: (_, i) => children[i],
        ),
      );
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.count, required this.selected, required this.onTap});
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.onAmber : AppColors.text;
    return Semantics(
      label: '$label, $count racconti${selected ? ', filtro attivo' : ''}',
      excludeSemantics: true,
      child: FilterChip(
        selected: selected,
        onSelected: (_) => onTap(),
        avatar: selected ? Icon(Icons.check_rounded, size: 16, color: fg) : null,
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
            const SizedBox(width: 6),
            Text('$count', style: TextStyle(color: fg.withValues(alpha: 0.6), fontWeight: FontWeight.w500, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
