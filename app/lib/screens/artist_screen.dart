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
import 'timeline_screen.dart' show EventTile;

/// Pagina di un artista: carta d'identità, canzoni raccontate, tappe principali.
class ArtistScreen extends StatefulWidget {
  const ArtistScreen({super.key, required this.artistId, required this.name});
  final String artistId;
  final String name;

  @override
  State<ArtistScreen> createState() => _ArtistScreenState();
}

class _ArtistScreenState extends State<ArtistScreen> {
  Future<ArtistDetail>? _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= AppScope.of(context).api.artist(widget.artistId);
  }

  void _openTimeline() {
    AppScope.of(context).nav.showTimeline([widget.artistId]);
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final side = math.max(Space.l, (width - 900) / 2);
    final pad = EdgeInsets.symmetric(horizontal: side);

    return Scaffold(
      body: FutureBuilder<ArtistDetail>(
        future: _future,
        builder: (context, snap) {
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _Header(artistId: widget.artistId, name: widget.name, detail: snap.data, onTimeline: _openTimeline)),
              if (snap.hasError)
                SliverToBoxAdapter(
                  child: MessageState.error(
                    message: friendlyError(snap.error!),
                    onRetry: () => setState(() => _future = AppScope.of(context).api.artist(widget.artistId)),
                  ),
                )
              else if (!snap.hasData)
                SliverPadding(
                  padding: pad.copyWith(top: Space.xl),
                  sliver: const SliverToBoxAdapter(
                    child: Shimmer(
                      child: Column(children: [
                        SkeletonBox(height: 16),
                        SizedBox(height: Space.s),
                        SkeletonBox(height: 16),
                        SizedBox(height: Space.xl),
                        SkeletonBox(height: 64, radius: 12),
                        SizedBox(height: Space.xs),
                        SkeletonBox(height: 64, radius: 12),
                      ]),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: pad.copyWith(bottom: 140),
                  sliver: SliverList.list(children: _body(context, snap.data!)),
                ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _body(BuildContext context, ArtistDetail d) {
    final current = d.members.where((m) => m.current).toList();
    final former = d.members.where((m) => !m.current).toList();
    final tales = d.stories.where((s) => !s.isInterview).toList();
    final interviews = d.stories.where((s) => s.isInterview).toList();
    final ended = d.endedYear != null;
    return [
      if (d.about != null) ...[
        const SizedBox(height: Space.l),
        Text(d.about!, style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.6)),
      ],
      if (d.summary.hasCard) ...[
        const _Section('Carta d’identità'),
        _IdCard(detail: d),
      ],
      if (d.members.isNotEmpty) ...[
        _Section(ended ? 'Formazione' : 'Formazione attuale'),
        for (final m in (ended ? d.members : current)) _MemberRow(member: m),
        if (!ended && former.isNotEmpty) ...[
          const _Section('Ex componenti', small: true),
          for (final m in former) _MemberRow(member: m),
        ],
      ],
      if (tales.isNotEmpty) ...[
        _Section(tales.length == 1 ? 'La canzone raccontata' : 'Le canzoni raccontate'),
        for (final s in tales)
          Padding(padding: const EdgeInsets.only(bottom: Space.xs), child: StoryRow(story: s, showArtist: false)),
      ],
      if (interviews.isNotEmpty) ...[
        _Section(interviews.length == 1 ? 'L’intervista' : 'Le interviste'),
        for (final s in interviews)
          Padding(padding: const EdgeInsets.only(bottom: Space.xs), child: StoryRow(story: s, showArtist: false)),
      ],
      if (d.events.isNotEmpty) ...[
        _Section('Tappe principali', trailing: TextButton.icon(
          onPressed: _openTimeline,
          icon: const Icon(Icons.timeline_rounded, size: 18),
          label: const Text('Linea del tempo'),
        )),
        for (final e in d.events.take(6)) EventTile(event: e, showArtist: false),
        if (d.events.length > 6)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(onPressed: _openTimeline, child: Text('Altre ${d.events.length - 6} tappe nella linea del tempo')),
          ),
      ],
      if (!d.summary.hasCard)
        Padding(
          padding: const EdgeInsets.only(top: Space.xl),
          child: Text('La carta d’identità di questo artista è in preparazione.', style: Theme.of(context).textTheme.bodySmall),
        ),
    ];
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.artistId, required this.name, required this.detail, required this.onTimeline});
  final String artistId;
  final String name;
  final ArtistDetail? detail;
  final VoidCallback onTimeline;

  @override
  Widget build(BuildContext context) {
    final p = CoverPalettes.of(artistId);
    final d = detail;
    final meta = [
      if (d?.summary.kind != null) d!.summary.kind == 'solista' ? 'Solista' : 'Band',
      if (d?.summary.origin != null) d!.summary.origin!,
      ?d?.activity,
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(AppColors.bg, p[1], 0.9)!, AppColors.bg],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Space.xs, Space.xxs, Space.l, Space.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                    tooltip: 'Indietro',
                  ),
                  const Expanded(child: Center(child: Wordmark(height: 24))),
                  const SizedBox(width: 48 - Space.l + Space.xs),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(left: Space.s),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 900),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Hero(tag: 'artist-$artistId', child: ArtistPoster(artistId: artistId, name: name, size: 112, radius: Radii.card)),
                        const SizedBox(width: Space.l),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('ARTISTA', style: AppText.overline(context)),
                              const SizedBox(height: Space.xxs),
                              MetalText(name.toUpperCase(), maxLines: 2, style: AppText.display(context).copyWith(fontSize: 34)),
                              if (meta.isNotEmpty) ...[
                                const SizedBox(height: Space.xxs),
                                Text(meta.join(' · '), style: Theme.of(context).textTheme.bodyMedium),
                              ],
                              const SizedBox(height: Space.s),
                              OutlinedButton.icon(
                                onPressed: onTimeline,
                                icon: const Icon(Icons.timeline_rounded, size: 18),
                                label: const Text('Linea del tempo'),
                                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Riquadro con i dati anagrafici, come un documento.
class _IdCard extends StatelessWidget {
  const _IdCard({required this.detail});
  final ArtistDetail detail;

  @override
  Widget build(BuildContext context) {
    final s = detail.summary;
    final rows = [
      ('Tipo', s.kind == 'solista' ? 'Solista' : 'Band'),
      if (s.origin != null) ('Origine', s.origin!),
      if (s.formedYear != null) (s.kind == 'solista' ? 'Debutto' : 'Fondazione', '${s.formedYear}'),
      if (detail.endedYear != null) ('Scioglimento', '${detail.endedYear}') else if (s.formedYear != null) ('Stato', 'In attività'),
      if (detail.genres.isNotEmpty) ('Generi', detail.genres.map(capitalize).join(', ')),
      if (detail.members.isNotEmpty) ('Componenti', '${detail.members.length} nel corso degli anni'),
    ];
    return Container(
      padding: const EdgeInsets.all(Space.m),
      decoration: BoxDecoration(
        color: AppColors.surface1,
        borderRadius: Radii.cardBr,
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          for (final (label, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.xxs + 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 120, child: Text(label.toUpperCase(), style: AppText.overline(context, color: AppColors.textMuted))),
                  Expanded(child: Text(value, style: Theme.of(context).textTheme.titleSmall)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({required this.member});
  final Member member;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xxs),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.surface2, border: Border.all(color: AppColors.outline)),
              child: Text(member.name.isEmpty ? '?' : member.name[0].toUpperCase(),
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.gold)),
            ),
            const SizedBox(width: Space.s),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(member.name, style: Theme.of(context).textTheme.titleSmall),
                  if (member.role != null) Text(member.role!, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            Text(member.years, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      );
}

class _Section extends StatelessWidget {
  const _Section(this.title, {this.trailing, this.small = false});
  final String title;
  final Widget? trailing;
  final bool small;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: small ? Space.m : Space.xxl, bottom: Space.s),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(title, style: small ? Theme.of(context).textTheme.titleSmall?.copyWith(color: AppColors.textMuted) : AppText.title(context)),
              ),
            ),
            ?trailing,
          ],
        ),
      );
}
