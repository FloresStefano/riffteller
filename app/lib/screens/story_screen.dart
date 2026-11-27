import 'package:flutter/material.dart';

import '../api/models.dart';
import '../app_scope.dart';
import '../player/playback_controller.dart';
import '../theme.dart';
import '../widgets/cover_art.dart';
import '../widgets/listen_links.dart';
import '../widgets/synced_text.dart';
import '../widgets/waveform.dart';
import 'common.dart';

/// "In riproduzione": player, link alla canzone originale e testo sincronizzato.
class StoryScreen extends StatefulWidget {
  const StoryScreen({super.key, required this.summary});
  final StorySummary summary;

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
    if (cur != null && cur.summary.id == widget.summary.id) return cur;
    return scope.api.story(widget.summary.id);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.summary;
    return Scaffold(
      body: GlowBackground(
        colors: RT.paletteFor(s.id),
        child: SafeArea(
          child: FutureBuilder<StoryDetail>(
            future: _detail,
            builder: (context, snap) {
              if (snap.hasError) {
                return Column(
                  children: [
                    _TopBar(summary: s),
                    Expanded(
                      child: Center(
                        child: ErrorRetry(
                          message: errorText(snap.error!),
                          onRetry: () => setState(() => _detail = _load()),
                        ),
                      ),
                    ),
                  ],
                );
              }
              if (!snap.hasData) {
                return Column(children: [_TopBar(summary: s), const Expanded(child: NeonLoader())]);
              }
              return _StoryBody(detail: snap.data!);
            },
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.summary});
  final StorySummary summary;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
        child: Row(
          children: [
            IconButton(
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
              tooltip: 'Chiudi',
            ),
            Expanded(
              child: Text(
                summary.type == StoryType.famousSong ? 'FAMOUS SONG' : 'ACCADDE OGGI',
                textAlign: TextAlign.center,
                style: const TextStyle(letterSpacing: 2, fontWeight: FontWeight.w700, color: RT.textDim, fontSize: 12),
              ),
            ),
            const SizedBox(width: 48),
          ],
        ),
      );
}

class _StoryBody extends StatelessWidget {
  const _StoryBody({required this.detail});
  final StoryDetail detail;

  @override
  Widget build(BuildContext context) {
    final pb = AppScope.of(context).playback;
    return ListenableBuilder(
      listenable: pb,
      builder: (context, _) {
        final current = pb.isCurrent(detail.summary.id);
        final transcript = _Transcript(detail: detail, pb: pb, active: current);
        final player = _PlayerPanel(detail: detail, pb: pb, current: current);

        return LayoutBuilder(builder: (context, c) {
          if (c.maxWidth >= 900) {
            return Column(
              children: [
                _TopBar(summary: detail.summary),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 420,
                        child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(32, 16, 24, 32), child: player),
                      ),
                      Expanded(child: transcript),
                    ],
                  ),
                ),
              ],
            );
          }
          return Column(
            children: [
              _TopBar(summary: detail.summary),
              Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 0), child: player),
              Expanded(child: transcript),
            ],
          );
        });
      },
    );
  }
}

class _PlayerPanel extends StatelessWidget {
  const _PlayerPanel({required this.detail, required this.pb, required this.current});
  final StoryDetail detail;
  final PlaybackController pb;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final s = detail.summary;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final height = MediaQuery.sizeOf(context).height;
    // Su schermi bassi la copertina sparisce, per lasciare spazio al testo.
    final showCover = wide || height >= 700;
    final coverSize = wide ? 300.0 : (height < 780 ? 120.0 : 170.0);
    final colors = RT.paletteFor(s.id);
    final subtitle = s.type == StoryType.famousSong
        ? [s.artist, if (s.year != null) '${s.year}'].whereType<String>().join(' · ')
        : itDate(s.date);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showCover) ...[
          Center(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                boxShadow: [BoxShadow(color: colors[0].withValues(alpha: 0.35), blurRadius: 40, spreadRadius: -6)],
              ),
              child: Hero(tag: 'cover-${s.id}', child: CoverArt(seed: s.id, size: coverSize, radius: 28)),
            ),
          ),
          const SizedBox(height: 16),
        ],
        Text(s.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: RT.display(wide ? 28 : 24)),
        const SizedBox(height: 4),
        Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: RT.textDim, fontSize: 15)),
        const SizedBox(height: 12),
        ValueListenableBuilder<Duration>(
          valueListenable: pb.positionNotifier,
          builder: (context, pos, _) {
            final p = current ? pos : Duration.zero;
            final d = (current ? pb.duration : null) ?? s.duration;
            return Column(
              children: [
                WaveformSeekBar(
                  seed: s.id,
                  position: p,
                  duration: d,
                  height: 46,
                  onSeek: (to) async {
                    if (!current) await pb.open(detail, autoplay: false);
                    await pb.seek(to);
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(formatDuration(p), style: const TextStyle(color: RT.textDim, fontSize: 12)),
                      Text(formatDuration(d), style: const TextStyle(color: RT.textDim, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _SpeedChip(speed: pb.speed, onTap: pb.toggleSpeed),
            IconButton(
              onPressed: current ? () => pb.skip(-10) : null,
              icon: const Icon(Icons.replay_10_rounded, size: 30),
              tooltip: 'Indietro 10 secondi',
            ),
            _PlayButton(
              playing: current && pb.playing,
              loading: current && pb.buffering && pb.playing,
              colors: colors,
              onTap: () => current ? pb.toggle() : pb.open(detail),
            ),
            IconButton(
              onPressed: current ? () => pb.skip(10) : null,
              icon: const Icon(Icons.forward_10_rounded, size: 30),
              tooltip: 'Avanti 10 secondi',
            ),
            const SizedBox(width: 52),
          ],
        ),
        if (current && pb.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(pb.error!, textAlign: TextAlign.center, style: const TextStyle(color: RT.magenta)),
          ),
        if (!detail.links.isEmpty) ...[
          const SizedBox(height: 14),
          ListenLinks(links: detail.links),
        ],
      ],
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.playing, required this.loading, required this.colors, required this.onTap});
  final bool playing;
  final bool loading;
  final List<Color> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: playing ? 'Pausa' : 'Riproduci',
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              boxShadow: [BoxShadow(color: colors[0].withValues(alpha: playing ? 0.6 : 0.3), blurRadius: playing ? 28 : 16)],
            ),
            child: loading
                ? const Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator(strokeWidth: 2.5, color: RT.bg))
                : Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: RT.bg, size: 40),
          ),
        ),
      );
}

class _SpeedChip extends StatelessWidget {
  const _SpeedChip({required this.speed, required this.onTap});
  final double speed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: 'Velocità',
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            width: 52,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: speed == 1.0 ? RT.glassBorder : RT.cyan),
            ),
            child: Text(
              speed == 1.0 ? '1x' : '1,25x',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w800, color: speed == 1.0 ? RT.textDim : RT.cyan, fontSize: 13),
            ),
          ),
        ),
      );
}

class _Transcript extends StatelessWidget {
  const _Transcript({required this.detail, required this.pb, required this.active});
  final StoryDetail detail;
  final PlaybackController pb;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final accent = RT.paletteFor(detail.summary.id)[0];
    return ShaderMask(
      shaderCallback: (r) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent],
        stops: [0, 0.06, 0.88, 1],
      ).createShader(r),
      blendMode: BlendMode.dstIn,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 160),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: SyncedText(
              text: detail.text,
              timing: detail.timing,
              position: pb.positionNotifier,
              accent: accent,
              active: active,
              onSeek: (to) async {
                if (!active) {
                  await pb.open(detail, autoplay: false);
                }
                await pb.seek(to);
                if (!pb.playing) await pb.play();
              },
            ),
          ),
        ),
      ),
    );
  }
}
