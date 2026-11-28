import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../app_scope.dart';
import '../ui/app_theme.dart';
import '../ui/format.dart';
import '../ui/tokens.dart';
import '../ui/widgets/brand.dart';
import '../ui/widgets/metal.dart';
import '../ui/widgets/pressable.dart';
import '../ui/widgets/skeleton.dart';
import '../ui/widgets/states.dart';
import 'artist_screen.dart';

/// Sezione "Artisti": chi ha almeno una canzone raccontata, in ordine alfabetico.
class ArtistsScreen extends StatefulWidget {
  const ArtistsScreen({super.key});
  @override
  State<ArtistsScreen> createState() => _ArtistsScreenState();
}

class _ArtistsScreenState extends State<ArtistsScreen> with AutomaticKeepAliveClientMixin {
  Future<List<ArtistSummary>>? _future;
  String _q = '';

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= AppScope.of(context).api.artists();
  }

  Future<void> _reload() async {
    final f = AppScope.of(context).api.artists();
    setState(() => _future = f);
    await f.catchError((_) => <ArtistSummary>[]);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final width = MediaQuery.sizeOf(context).width;
    final side = math.max(Space.l, (width - 900) / 2);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.amber,
          onRefresh: _reload,
          child: FutureBuilder<List<ArtistSummary>>(
            future: _future,
            builder: (context, snap) {
              final all = snap.data ?? const <ArtistSummary>[];
              final q = _q.toLowerCase();
              final items = q.isEmpty ? all : all.where((a) => a.name.toLowerCase().contains(q)).toList();
              return CustomScrollView(
                slivers: [
                  SliverPersistentHeader(pinned: true, delegate: BrandBarDelegate(inset: side)),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(side, micBadgeOverhang + Space.m, side, Space.m),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MetalText('Artisti', style: AppText.display(context)),
                          const SizedBox(height: Space.xs),
                          Text(
                            snap.hasData
                                ? '${all.length} ${all.length == 1 ? 'artista' : 'artisti'} con almeno una canzone raccontata'
                                : 'Gli artisti delle canzoni raccontate',
                            style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: AppColors.textMuted),
                          ),
                          if (all.length > 6) ...[
                            const SizedBox(height: Space.m),
                            TextField(
                              onChanged: (v) => setState(() => _q = v.trim()),
                              decoration: const InputDecoration(hintText: 'Cerca un artista', prefixIcon: Icon(Icons.search_rounded)),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (snap.hasError)
                    SliverToBoxAdapter(child: MessageState.error(message: friendlyError(snap.error!), onRetry: _reload))
                  else if (!snap.hasData)
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: side),
                      sliver: SliverList.list(children: [for (var i = 0; i < 5; i++) const Shimmer(child: _ArtistTileSkeleton())]),
                    )
                  else if (items.isEmpty)
                    SliverToBoxAdapter(
                      child: all.isEmpty
                          ? const MessageState(
                              icon: Icons.mic_none_rounded,
                              title: 'Ancora nessun artista',
                              message: 'Gli artisti compaiono qui con la prima canzone raccontata.',
                            )
                          : MessageState(
                              icon: Icons.search_off_rounded,
                              title: 'Nessun artista trovato',
                              message: 'Nessun nome contiene “$_q”.',
                            ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(side, 0, side, 140),
                      sliver: SliverList.separated(
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: Space.xs),
                        itemBuilder: (_, i) => _ArtistTile(artist: items[i]),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

void openArtist(BuildContext context, String id, String name) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => ArtistScreen(artistId: id, name: name)));
}

class _ArtistTile extends StatelessWidget {
  const _ArtistTile({required this.artist});
  final ArtistSummary artist;

  @override
  Widget build(BuildContext context) {
    final years = artist.firstYear == null
        ? null
        : (artist.firstYear == artist.lastYear ? '${artist.firstYear}' : '${artist.firstYear}–${artist.lastYear}');
    final sub = [if (artist.genre != null) capitalize(artist.genre!), ?years, artist.storiesLabel].join(' · ');
    return Pressable(
      onTap: () => openArtist(context, artist.id, artist.name),
      borderRadius: Radii.cardBr,
      semanticLabel: '${artist.name}, $sub',
      child: Container(
        padding: const EdgeInsets.all(Space.s),
        decoration: BoxDecoration(
          color: AppColors.surface1,
          borderRadius: Radii.cardBr,
          border: Border.all(color: AppColors.outline),
        ),
        child: Row(
          children: [
            Hero(tag: 'artist-${artist.id}', child: ArtistPoster(artistId: artist.id, name: artist.name, size: 64)),
            const SizedBox(width: Space.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(artist.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.title(context)),
                  const SizedBox(height: 2),
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyMedium),
                  if (artist.origin != null) ...[
                    const SizedBox(height: 2),
                    Text(artist.origin!, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.textFaint),
          ],
        ),
      ),
    );
  }
}

class _ArtistTileSkeleton extends StatelessWidget {
  const _ArtistTileSkeleton();
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.only(bottom: Space.xs),
        child: Row(
          children: [
            SkeletonBox(width: 64, height: 64, radius: 12),
            SizedBox(width: Space.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [SkeletonBox(width: 140, height: 18), SizedBox(height: Space.xs), SkeletonBox(width: 200, height: 12)],
              ),
            ),
          ],
        ),
      );
}
