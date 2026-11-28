import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../app_scope.dart';
import '../player/playback_controller.dart';
import '../ui/app_theme.dart';
import '../ui/format.dart';
import '../ui/tokens.dart';
import '../ui/widgets/brand.dart';
import '../ui/widgets/play_button.dart';
import '../ui/widgets/skeleton.dart';
import '../ui/widgets/states.dart';
import '../ui/widgets/story_cards.dart';
import '../ui/widgets/vinyl_cover.dart';
import '../widgets/synced_text.dart';
import 'artists_screen.dart' show openArtist;

/// Player completo: copertina, controlli, link all'originale e testo sincronizzato.
class StoryScreen extends StatefulWidget {
  const StoryScreen({super.key, required this.summary, this.autoplay = false, this.heroTag});
  final StorySummary summary;
  final bool autoplay;
  final String? heroTag;

  @override
  State<StoryScreen> createState() => _StoryScreenState();
}

class _StoryScreenState extends State<StoryScreen> {
  Future<StoryDetail>? _detail;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _detail ??= _load();
  }

  Future<StoryDetail> _load() async {
    final scope = AppScope.of(context);
    final cur = scope.playback.story;
    final d = cur != null && cur.summary.id == widget.summary.id ? cur : await scope.api.story(widget.summary.id);
    if (widget.autoplay) scope.playback.open(d);
    return d;
  }

  @override
  Widget build(BuildContext context) {
    final p = CoverPalettes.of(widget.summary.paletteSeed);
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(-0.6, -1.1),
            radius: 1.4,
            colors: [Color.lerp(AppColors.bg, p[1], 0.55)!, AppColors.bg],
          ),
        ),
        child: SafeArea(
          child: FutureBuilder<StoryDetail>(
            future: _detail,
            builder: (context, snap) {
              if (snap.hasError) {
                return Column(children: [
                  _TopBar(onOriginal: null),
                  Expanded(
                    child: Center(
                      child: MessageState.error(
                        message: friendlyError(snap.error!),
                        onRetry: () => setState(() => _detail = _load()),
                      ),
                    ),
                  ),
                ]);
              }
              final tag = widget.heroTag ?? 'cover-${widget.summary.id}';
              if (!snap.hasData) return _LoadingBody(summary: widget.summary, heroTag: tag);
              return _StoryBody(detail: snap.data!, heroTag: tag);
            },
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onOriginal});
  final VoidCallback? onOriginal;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Space.xs, Space.xxs, Space.xs, 0),
        child: Row(
          children: [
            IconButton(
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
              tooltip: 'Chiudi',
            ),
            const Expanded(child: Center(child: Wordmark(height: 24))),
            if (onOriginal != null)
              IconButton(
                onPressed: onOriginal,
                icon: const Icon(Icons.queue_music_rounded),
                tooltip: 'Ascolta l’originale',
              )
            else
              const SizedBox(width: 48),
          ],
        ),
      );
}

class _LoadingBody extends StatelessWidget {
  const _LoadingBody({required this.summary, required this.heroTag});
  final StorySummary summary;
  final String heroTag;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          const _TopBar(onOriginal: null),
          const SizedBox(height: Space.l),
          Hero(tag: heroTag, child: VinylCover(seed: summary.paletteSeed, size: 140, radius: Radii.card)),
          const SizedBox(height: Space.l),
          Text(summary.title, style: AppText.headline(context), textAlign: TextAlign.center),
          const SizedBox(height: Space.xl),
          const Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: Space.xl),
              child: Shimmer(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(height: 18),
                    SizedBox(height: Space.s),
                    SkeletonBox(height: 18),
                    SizedBox(height: Space.s),
                    SkeletonBox(width: 220, height: 18),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
}

class _StoryBody extends StatelessWidget {
  const _StoryBody({required this.detail, required this.heroTag});
  final StoryDetail detail;
  final String heroTag;

  void _openOriginal(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => _OriginalSheet(detail: detail),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pb = AppScope.of(context).playback;
    return ListenableBuilder(
      listenable: pb,
      builder: (context, _) {
        final current = pb.isCurrent(detail.summary.id);
        final onOriginal = detail.links.isEmpty ? null : () => _openOriginal(context);
        final transcript = SyncedText(
          text: detail.text,
          timing: detail.timing,
          position: pb.positionNotifier,
          active: current,
          padding: const EdgeInsets.symmetric(horizontal: Space.xl),
          footer: detail.sources.isEmpty ? null : _Sources(detail.sources),
          labels: _speakerLabels(detail),
          onSeek: (to) async {
            if (!current) await pb.open(detail, autoplay: false);
            await pb.seek(to);
            if (!pb.playing) await pb.play();
          },
        );

        return LayoutBuilder(builder: (context, c) {
          final player = _PlayerPanel(detail: detail, pb: pb, current: current, onOriginal: onOriginal, compactHeight: c.maxHeight < 700, heroTag: heroTag);
          if (c.maxWidth >= 900) {
            return Column(
              children: [
                _TopBar(onOriginal: null),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 440,
                        child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(Space.xxl, Space.m, Space.xl, Space.xxl), child: player),
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(child: transcript),
                    ],
                  ),
                ),
              ],
            );
          }
          return Column(
            children: [
              // il link all'originale è già accanto ai controlli
              const _TopBar(onOriginal: null),
              Padding(padding: const EdgeInsets.symmetric(horizontal: Space.l), child: player),
              const SizedBox(height: Space.xs),
              const Divider(indent: Space.l, endIndent: Space.l),
              Expanded(child: transcript),
            ],
          );
        });
      },
    );
  }
}

class _PlayerPanel extends StatelessWidget {
  const _PlayerPanel({
    required this.detail,
    required this.pb,
    required this.current,
    required this.onOriginal,
    required this.compactHeight,
    required this.heroTag,
  });

  final StoryDetail detail;
  final PlaybackController pb;
  final bool current;
  final VoidCallback? onOriginal;
  final bool compactHeight;
  final String heroTag;

  @override
  Widget build(BuildContext context) {
    final s = detail.summary;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final coverSize = wide ? 320.0 : (compactHeight ? 0.0 : (MediaQuery.sizeOf(context).height < 800 ? 132.0 : 180.0));
    final p = CoverPalettes.of(s.paletteSeed);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (coverSize > 0) ...[
          Center(
            child: DecoratedBox(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(Radii.sheet), boxShadow: Shadows.glow(p[0], strength: 0.3, blur: 48)),
              child: Hero(
                tag: heroTag,
                child: VinylCover(seed: s.paletteSeed, size: coverSize, radius: Radii.sheet, spinning: current && pb.playing),
              ),
            ),
          ),
          const SizedBox(height: Space.l),
        ],
        Text(s.title, textAlign: wide ? TextAlign.start : TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: wide ? AppText.display(context) : AppText.headline(context)),
        const SizedBox(height: Space.xxs),
        Row(
          mainAxisAlignment: wide ? MainAxisAlignment.start : MainAxisAlignment.center,
          children: [
            Flexible(
              child: s.artistId == null
                  ? Text(s.byline, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: AppColors.textMuted))
                  // il nome dell'artista porta alla sua pagina
                  : InkWell(
                      onTap: () => openArtist(context, s.artistId!, s.artist ?? ''),
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: Space.xxs, vertical: 2),
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(text: s.artist, style: const TextStyle(color: AppColors.gold, decoration: TextDecoration.underline, decorationColor: AppColors.gold)),
                            if (s.year != null) TextSpan(text: ' · ${s.year}'),
                          ]),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: AppColors.textMuted),
                        ),
                      ),
                    ),
            ),
            if (s.genre != null) ...[const SizedBox(width: Space.xs), Tag(s.genre!)],
            if (s.isInterview) ...[const SizedBox(width: Space.xs), const Tag('Intervista', color: AppColors.goldSoft)],
          ],
        ),
        const SizedBox(height: Space.m),
        _SeekBar(detail: detail, pb: pb, current: current),
        const SizedBox(height: Space.xxs),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _SpeedButton(speed: pb.speed, onTap: pb.toggleSpeed),
            IconButton(
              onPressed: current ? () => pb.skip(-10) : null,
              icon: const Icon(Icons.replay_10_rounded, size: 30),
              tooltip: 'Indietro di 10 secondi',
            ),
            PlayButton(
              playing: current && pb.playing,
              busy: current && (pb.loading || (pb.buffering && pb.playing)),
              onPressed: () => current ? pb.toggle() : pb.open(detail),
            ),
            IconButton(
              onPressed: current ? () => pb.skip(10) : null,
              icon: const Icon(Icons.forward_10_rounded, size: 30),
              tooltip: 'Avanti di 10 secondi',
            ),
            SizedBox(
              width: 56,
              child: wide || onOriginal == null
                  ? null
                  : IconButton(onPressed: onOriginal, icon: const Icon(Icons.north_east_rounded), tooltip: 'Ascolta l’originale'),
            ),
          ],
        ),
        if (current && pb.error != null)
          Padding(
            padding: const EdgeInsets.only(top: Space.xs),
            child: Text(pb.error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.ampRed)),
          ),
        if (wide && !detail.links.isEmpty) ...[
          const SizedBox(height: Space.xl),
          _OriginalLinks(links: detail.links),
        ],
      ],
    );
  }
}

/// Barra di avanzamento trascinabile con tempo trascorso e rimanente.
class _SeekBar extends StatefulWidget {
  const _SeekBar({required this.detail, required this.pb, required this.current});
  final StoryDetail detail;
  final PlaybackController pb;
  final bool current;

  @override
  State<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<_SeekBar> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final saved = AppScope.of(context).progress.of(widget.detail.summary.id);
    return ValueListenableBuilder<Duration>(
      valueListenable: widget.pb.positionNotifier,
      builder: (context, pos, _) {
        final total = (widget.current ? widget.pb.duration : null) ?? widget.detail.summary.duration;
        final position = widget.current ? pos : (saved?.position ?? Duration.zero);
        final max = total.inMilliseconds.toDouble().clamp(1.0, double.infinity);
        final value = (_drag ?? position.inMilliseconds.toDouble()).clamp(0.0, max);
        final shown = Duration(milliseconds: value.round());
        return Column(
          children: [
            SliderTheme(
              data: SliderTheme.of(context).copyWith(padding: EdgeInsets.zero),
              child: SizedBox(
                height: 32,
                child: Slider(
                  value: value,
                  max: max,
                  semanticFormatterCallback: (v) => 'Posizione ${formatDuration(Duration(milliseconds: v.round()))}',
                  onChangeStart: (v) => setState(() => _drag = v),
                  onChanged: (v) => setState(() => _drag = v),
                  onChangeEnd: (v) async {
                    setState(() => _drag = null);
                    if (!widget.current) await widget.pb.open(widget.detail, autoplay: false);
                    await widget.pb.seek(Duration(milliseconds: v.round()));
                  },
                ),
              ),
            ),
            const SizedBox(height: Space.xxs),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(formatDuration(shown), style: _timeStyle(context)),
                Text('-${formatDuration(total - shown)}', style: _timeStyle(context)),
              ],
            ),
          ],
        );
      },
    );
  }

  TextStyle? _timeStyle(BuildContext context) =>
      Theme.of(context).textTheme.bodySmall?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}

class _SpeedButton extends StatelessWidget {
  const _SpeedButton({required this.speed, required this.onTap});
  final double speed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final on = speed != 1.0;
    return Tooltip(
      message: 'Velocità di lettura',
      child: Semantics(
        button: true,
        label: 'Velocità ${on ? '1,25' : '1'} per',
        child: InkWell(
          borderRadius: BorderRadius.circular(Radii.pill),
          onTap: onTap,
          child: AnimatedContainer(
            duration: Motion.fast,
            width: 56,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Radii.pill),
              color: on ? AppColors.amber.withValues(alpha: 0.15) : Colors.transparent,
              border: Border.all(color: on ? AppColors.amber : AppColors.outlineStrong),
            ),
            child: Text(on ? '1,25×' : '1×',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: on ? AppColors.amber : AppColors.textMuted)),
          ),
        ),
      ),
    );
  }
}

class _OriginalSheet extends StatelessWidget {
  const _OriginalSheet({required this.detail});
  final StoryDetail detail;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.l),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Ascolta l’originale', style: AppText.title(context)),
              const SizedBox(height: Space.xxs),
              Text('${detail.summary.title} · ${detail.summary.artist ?? ''}', style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: Space.m),
              _OriginalLinks(links: detail.links),
              const SizedBox(height: Space.s),
              Text('Si apre l’app o il sito ufficiale. Riff Teller non riproduce la canzone originale.',
                  style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      );
}

class _OriginalLinks extends StatelessWidget {
  const _OriginalLinks({required this.links});
  final SongLinks links;

  @override
  Widget build(BuildContext context) {
    final items = [
      if (links.apple != null) ('Apple Music', Icons.music_note_rounded, links.apple!),
      if (links.youtube != null) ('YouTube Music', Icons.smart_display_rounded, links.youtube!),
      if (links.spotify != null) ('Spotify', Icons.graphic_eq_rounded, links.spotify!),
    ];
    return Column(
      children: [
        for (final (label, icon, url) in items)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.xs),
            child: Material(
              color: AppColors.surface2,
              shape: RoundedRectangleBorder(borderRadius: Radii.chipBr, side: const BorderSide(color: AppColors.outline)),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                leading: Icon(icon, color: AppColors.amber),
                title: Text('Ascolta su $label', style: Theme.of(context).textTheme.titleSmall),
                trailing: const Icon(Icons.north_east_rounded, size: 18, color: AppColors.textMuted),
                onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
              ),
            ),
          ),
      ],
    );
  }
}

/// "Le fonti utilizzate": in fondo al testo, separate dal racconto, solo per approfondire.
class _Sources extends StatelessWidget {
  const _Sources(this.sources);
  final List<SourceLink> sources;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: Space.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(color: AppColors.outline, height: 1),
          const SizedBox(height: Space.l),
          Semantics(header: true, child: Text('Le fonti utilizzate', style: AppText.title(context))),
          const SizedBox(height: Space.xxs),
          Text('Per approfondire la storia di questa canzone.', style: t.bodySmall?.copyWith(color: AppColors.textMuted)),
          const SizedBox(height: Space.s),
          for (final s in sources)
            InkWell(
              borderRadius: BorderRadius.circular(Radii.chip),
              onTap: () => launchUrl(Uri.parse(s.url), mode: LaunchMode.externalApplication),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.xs, horizontal: Space.xxs),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(Icons.link_rounded, size: 18, color: AppColors.gold),
                    ),
                    const SizedBox(width: Space.s),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.title, style: t.bodyMedium?.copyWith(color: AppColors.text)),
                          if (s.host.isNotEmpty) Text(s.host, style: t.bodySmall?.copyWith(color: AppColors.textMuted)),
                        ],
                      ),
                    ),
                    const Icon(Icons.open_in_new_rounded, size: 16, color: AppColors.textMuted),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Colori di chi parla nelle interviste, nell'ordine del cast.
const _speakerColors = [AppColors.amber, AppColors.compareB, AppColors.goldSoft, AppColors.chrome, AppColors.ampRed, AppColors.gold];

/// Nelle interviste, il nome di chi parla sopra la prima frase di ogni battuta.
Map<int, Widget> _speakerLabels(StoryDetail d) {
  final script = d.script;
  if (script == null) return const {};
  final byStart = {for (var i = 0; i < d.timing.sentences.length; i++) d.timing.sentences[i].c0: i};
  final out = <int, Widget>{};
  for (final line in script.lines) {
    // la prima frase che comincia dentro la battuta
    var i = byStart[line.c0];
    i ??= d.timing.sentences.indexWhere((s) => s.c0 >= line.c0 && s.c0 < line.c1);
    if (i < 0) continue;
    final idx = script.indexOf(line.who);
    out[i] = _SpeakerLabel(
      name: script.member(line.who)?.name ?? line.who,
      color: _speakerColors[(idx < 0 ? 0 : idx) % _speakerColors.length],
    );
  }
  return out;
}

class _SpeakerLabel extends StatelessWidget {
  const _SpeakerLabel({required this.name, required this.color});
  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: Space.xxs),
        child: Row(
          children: [
            Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: Space.xs),
            Text(name.toUpperCase(), style: AppText.overline(context, color: color).copyWith(letterSpacing: 1.4)),
          ],
        ),
      );
}
