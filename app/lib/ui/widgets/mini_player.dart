import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../nav.dart';
import '../tokens.dart';
import 'play_button.dart';
import 'pressable.dart';
import 'vinyl_cover.dart';

/// Mini-player fisso in basso: compare quando c'è un racconto caricato.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key, this.safeBottom = true});

  /// false quando sotto c'è già la barra di navigazione (che gestisce il margine).
  final bool safeBottom;

  @override
  Widget build(BuildContext context) {
    final pb = AppScope.of(context).playback;
    return ListenableBuilder(
      listenable: pb,
      builder: (context, _) {
        final st = pb.story;
        return AnimatedSwitcher(
          duration: Motion.medium,
          switchInCurve: Motion.curve,
          transitionBuilder: (child, a) => SizeTransition(sizeFactor: a, alignment: Alignment.topCenter, child: FadeTransition(opacity: a, child: child)),
          child: st == null
              ? const SizedBox(width: double.infinity, key: ValueKey('empty'))
              : SafeArea(
                  key: ValueKey(st.summary.id),
                  top: false,
                  bottom: safeBottom,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(Space.s, 0, Space.s, Space.s),
                    // heightFactor 1: occupa solo l'altezza del player, in fondo allo schermo
                    child: Align(
                      heightFactor: 1,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: Material(
                          color: AppColors.surface2,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: Radii.cardBr,
                            side: const BorderSide(color: AppColors.outline),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Pressable(
                            onTap: () => openStory(context, st.summary),
                            scale: 0.99,
                            semanticLabel: 'Apri il player: ${st.summary.title}',
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(Space.s, Space.xs, Space.xxs, Space.xs),
                                  child: Row(
                                    children: [
                                      VinylCover(seed: st.summary.paletteSeed, size: 44, radius: 10, spinning: pb.playing),
                                      const SizedBox(width: Space.s),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(st.summary.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context).textTheme.titleSmall),
                                            Text(st.summary.byline, maxLines: 1, overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context).textTheme.bodySmall),
                                          ],
                                        ),
                                      ),
                                      PlayButton(
                                        playing: pb.playing,
                                        busy: pb.loading || (pb.buffering && pb.playing),
                                        onPressed: pb.toggle,
                                        size: 44,
                                        filled: false,
                                      ),
                                      IconButton(
                                        onPressed: pb.close,
                                        icon: const Icon(Icons.close_rounded, color: AppColors.textMuted),
                                        tooltip: 'Chiudi il player',
                                      ),
                                    ],
                                  ),
                                ),
                                ValueListenableBuilder<Duration>(
                                  valueListenable: pb.positionNotifier,
                                  builder: (context, pos, _) {
                                    final d = (pb.duration ?? st.summary.duration).inMilliseconds;
                                    return LinearProgressIndicator(
                                      value: d <= 0 ? 0 : (pos.inMilliseconds / d).clamp(0.0, 1.0),
                                      minHeight: 2,
                                      backgroundColor: Colors.transparent,
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}
