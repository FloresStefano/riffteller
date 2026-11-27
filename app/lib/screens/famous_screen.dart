import 'dart:async';

import 'package:flutter/material.dart';

import '../api/models.dart';
import '../app_scope.dart';
import '../theme.dart';
import 'common.dart';

/// Tab "Famous Song": lista con ricerca e caricamento a pagine.
class FamousScreen extends StatefulWidget {
  const FamousScreen({super.key});
  @override
  State<FamousScreen> createState() => _FamousScreenState();
}

class _FamousScreenState extends State<FamousScreen> with AutomaticKeepAliveClientMixin {
  final _items = <StorySummary>[];
  final _scroll = ScrollController();
  Timer? _debounce;
  String _q = '';
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  Object? _error;
  int _generation = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) _more();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_page == 0 && !_loading) _more();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _search(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      setState(() {
        _q = q;
        _items.clear();
        _page = 0;
        _hasMore = true;
        _error = null;
        _loading = false;
        _generation++;
      });
      _more();
    });
  }

  Future<void> _more() async {
    if (_loading || !_hasMore) return;
    final gen = _generation;
    setState(() => _loading = true);
    try {
      final p = await AppScope.of(context).api.stories(type: StoryType.famousSong, q: _q, page: _page + 1);
      if (gen != _generation || !mounted) return;
      setState(() {
        _items.addAll(p.items);
        _page = p.page;
        _hasMore = p.hasMore;
        _error = null;
      });
    } catch (e) {
      if (gen == _generation && mounted) setState(() => _error = e);
    } finally {
      if (gen == _generation && mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return CustomScrollView(
      controller: _scroll,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          sliver: SliverList.list(
            children: [
              const SizedBox(height: 30),
              Text('Famous Song', style: RT.display(34)),
              const SizedBox(height: 6),
              Text('Le canzoni che hanno fatto la storia, raccontate.',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: RT.textDim)),
              const SizedBox(height: 18),
              TextField(
                onChanged: _search,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'Cerca un titolo o un artista',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
          sliver: SliverList.builder(
            itemCount: _items.length + 1,
            itemBuilder: (context, i) {
              if (i < _items.length) return StoryTile(story: _items[i]);
              if (_error != null) return ErrorRetry(message: errorText(_error!), onRetry: _more);
              if (_loading) return const NeonLoader();
              if (_items.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    _q.isEmpty ? 'Ancora nessun racconto pubblicato.' : 'Nessun risultato per “$_q”.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: RT.textDim),
                  ),
                );
              }
              return const SizedBox.shrink();
            },
          ),
        ),
      ],
    );
  }
}
