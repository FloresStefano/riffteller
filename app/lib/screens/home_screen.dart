import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../app_scope.dart';
import '../ui/app_theme.dart';
import '../ui/format.dart';
import '../ui/tokens.dart';
import '../ui/widgets/skeleton.dart';
import '../ui/widgets/states.dart';
import '../ui/widgets/story_cards.dart';
import '../ui/widgets/brand.dart';

/// Scopri: il logo (la scritta resta fissa in alto), ricerca, continua ad ascoltare, filtri per
/// decennio e genere, ricerca e catalogo a griglia con caricamento a pagine.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _search = TextEditingController();

  // Quando compare il badge col microfono, la ricerca si sposta per lasciargli posto.
  final _scroll = ScrollController();
  final _badgeShown = ValueNotifier(false);
  double _badgeAt = double.infinity;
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

  // filtri disponibili
  Facets? _facets;

  // interviste: una fila a parte, con gli stessi filtri del catalogo
  List<StorySummary> _interviews = const [];
  int _ivGen = 0;

  bool get _filtering => _q.isNotEmpty || _decade != null || _genre != null;

  ApiClient get _api => AppScope.of(context).api;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_page == 0 && !_loading && _error == null && _items.isEmpty) _refresh();
  }

  @override
  void initState() {
    super.initState();
    // Le posizioni vanno lette dopo il layout del fotogramma, non durante lo scorrimento.
    _scroll.addListener(() => WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _updateBadgeRoom();
        }));
  }

  final _viewKey = GlobalKey();
  final _searchKey = GlobalKey();

  /// Sposta la ricerca solo se il badge è visibile e lei gli arriva sotto.
  void _updateBadgeRoom() {
    var under = false;
    final view = _viewKey.currentContext?.findRenderObject() as RenderBox?;
    final field = _searchKey.currentContext?.findRenderObject() as RenderBox?;
    if (_scroll.offset > _badgeAt && view != null && field != null) {
      final top = field.localToGlobal(Offset.zero).dy - view.localToGlobal(Offset.zero).dy;
      under = top < brandBarHeight + micBadgeOverhang;
    }
    _badgeShown.value = under;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    _badgeShown.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    _resetCatalog();
    await Future.wait([_loadMore(), _loadFacets(), _loadInterviews()]);
  }

  Future<void> _loadInterviews() async {
    final gen = ++_ivGen;
    try {
      final p = await _api.stories(q: _q, decade: _decade, genre: _genre, sort: _sort, format: StoryFormat.intervista);
      if (mounted && gen == _ivGen) setState(() => _interviews = p.items);
    } catch (_) {
      // la fila delle interviste è facoltativa: in caso di errore non si mostra
      if (mounted && gen == _ivGen) setState(() => _interviews = const []);
    }
  }

  Future<void> _loadFacets() async {
    try {
      final facets = await _api.facets();
      if (mounted) setState(() => _facets = facets);
    } catch (_) {
      // senza filtri si vede comunque il catalogo; l'errore lo mostra già lui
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
      final p = await _api.stories(q: _q, page: _page + 1, decade: _decade, genre: _genre, sort: _sort, format: StoryFormat.racconto);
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
    _loadInterviews();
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
    _loadInterviews();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final side = math.max(Space.l, (width - Space.maxContent) / 2);
    final pad = EdgeInsets.symmetric(horizontal: side);
    final progress = AppScope.of(context).progress;
    final logoSize = math.min(width, 460.0);
    _badgeAt = logoBadgeThreshold(logoSize);

    return Scaffold(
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
              key: _viewKey,
              controller: _scroll,
              slivers: [
                SliverPersistentHeader(
                  pinned: true,
                  delegate: LogoHeaderDelegate(logoSize: logoSize, inset: side),
                ),
                SliverToBoxAdapter(child: _Tagline(padding: pad)),
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _SearchHeader(
                    padding: pad,
                    shifted: _badgeShown,
                    child: _SearchField(
                      key: _searchKey,
                      controller: _search,
                      onChanged: _onSearch,
                      onClear: () {
                        _search.clear();
                        _apply(q: '');
                      },
                    ),
                  ),
                ),
                if (!_filtering) ...[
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
                if (_facets != null && _facets!.total > 0) SliverToBoxAdapter(child: _filters(pad)),
                if (_interviews.isNotEmpty) SliverToBoxAdapter(child: _interviewsRow(pad)),
                SliverPadding(
                  padding: pad,
                  sliver: SliverToBoxAdapter(child: _catalogHeader()),
                ),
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

  /// Le interviste a più voci, in una fila che scorre di lato.
  Widget _interviewsRow(EdgeInsets pad) {
    const w = 168.0;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: pad,
          child: Padding(
            padding: const EdgeInsets.only(top: Space.xxl, bottom: Space.s),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(header: true, child: Text('Interviste', style: AppText.title(context))),
                const SizedBox(height: 2),
                Text('Chi c’era racconta: più voci, una canzone.', style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
        ),
        SizedBox(
          height: w + 8 + 112 * textScale,
          child: ListView.separated(
            padding: pad,
            scrollDirection: Axis.horizontal,
            itemCount: _interviews.length,
            separatorBuilder: (_, _) => const SizedBox(width: Space.m),
            itemBuilder: (context, i) => SizedBox(width: w, child: StoryCard(story: _interviews[i])),
          ),
        ),
      ],
    );
  }

  Widget _catalogHeader() {
    final parts = [if (_q.isNotEmpty) '“$_q”', if (_decade != null) decadeLabel(_decade!), if (_genre != null) capitalize(_genre!)];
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
                  for (final s in StorySort.values) CheckedPopupMenuItem(value: s, checked: s == _sort, child: Text(s.label)),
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
                  child: Text(
                    parts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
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
          delegate: SliverChildBuilderDelegate((context, i) {
            if (showSkeletons) return const Shimmer(child: StoryCardSkeleton());
            if (i >= _items.length) {
              return _error != null
                  ? Center(
                      child: TextButton(onPressed: _loadMore, child: const Text('Riprova')),
                    )
                  : const Shimmer(child: StoryCardSkeleton());
            }
            final s = _items[i];
            final p = AppScope.of(context).progress.of(s.id);
            return StoryCard(story: s, progress: p != null && p.fraction > 0.03 && p.fraction < 0.95 ? p : null);
          }, childCount: count),
        );
      },
    );
  }
}

/// Sottotitolo sotto il logo.
class _Tagline extends StatelessWidget {
  const _Tagline({required this.padding});
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding.copyWith(top: Space.xxs, bottom: Space.s),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Text(
          'Come sono nate le canzoni famose, che cosa raccontano, perché sono diventate leggenda.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: AppColors.textMuted),
        ),
      ),
    ),
  );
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
  const _SearchField({super.key, required this.controller, required this.onChanged, required this.onClear});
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
  _SearchHeader({required this.child, required this.padding, required this.shifted});
  final Widget child;
  final EdgeInsets padding;
  final ValueListenable<bool> shifted;

  @override
  double get minExtent => 72;
  @override
  double get maxExtent => 72;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    // Con il badge col microfono visibile si sposta a destra per lasciargli posto.
    return ValueListenableBuilder<bool>(
      valueListenable: shifted,
      builder: (context, docked, child) => AnimatedContainer(
        duration: Motion.fast,
        curve: Motion.curve,
        color: AppColors.bg,
        padding: padding.copyWith(top: Space.xs, bottom: Space.xs, left: docked ? padding.left + micBadgeSize + Space.s : padding.left),
        alignment: Alignment.center,
        child: child,
      ),
      child: child,
    );
  }

  @override
  bool shouldRebuild(_SearchHeader old) => old.child != child || old.padding != padding || old.shifted != shifted;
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
            Text(
              label,
              style: TextStyle(color: fg, fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 6),
            Text(
              '$count',
              style: TextStyle(color: fg.withValues(alpha: 0.6), fontWeight: FontWeight.w500, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
