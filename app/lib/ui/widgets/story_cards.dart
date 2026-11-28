import 'package:flutter/material.dart';

import '../../api/models.dart';
import '../../data/progress_store.dart';
import '../app_theme.dart';
import '../format.dart';
import '../nav.dart';
import '../tokens.dart';
import 'pressable.dart';
import 'skeleton.dart';
import 'vinyl_cover.dart';

/// Etichetta piccola (genere, "Nuovo", …).
class Tag extends StatelessWidget {
  const Tag(
    this.label, {
    super.key,
    this.color = AppColors.gold,
    this.filled = false,
  });
  final String label;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: Space.xs, vertical: 3),
    decoration: BoxDecoration(
      color: filled ? color : color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(6),
      border: filled ? null : Border.all(color: color.withValues(alpha: 0.35)),
    ),
    child: Text(
      label.toUpperCase(),
      style: AppText.overline(
        context,
        color: filled ? AppColors.onAmber : color,
      ).copyWith(fontSize: 10, letterSpacing: 1.2),
    ),
  );
}

/// Segno "Intervista" sulle copertine.
class InterviewBadge extends StatelessWidget {
  const InterviewBadge({super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: Space.xs, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.scrim,
          borderRadius: BorderRadius.circular(Radii.pill),
          border: Border.all(color: AppColors.goldSoft.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.forum_rounded, size: 12, color: AppColors.goldSoft),
            const SizedBox(width: 4),
            Text('INTERVISTA', style: AppText.overline(context, color: AppColors.goldSoft).copyWith(fontSize: 9, letterSpacing: 1.1)),
          ],
        ),
      );
}

/// Card della griglia: copertina, titolo, artista · anno, durata o avanzamento.
class StoryCard extends StatelessWidget {
  const StoryCard({super.key, required this.story, this.progress});
  final StorySummary story;
  final ListeningProgress? progress;

  @override
  Widget build(BuildContext context) {
    final p = progress;
    return Pressable(
      onTap: () => openStory(context, story),
      borderRadius: Radii.cardBr,
      semanticLabel: '${story.title}, ${story.byline}',
      child: Padding(
        padding: const EdgeInsets.all(Space.xxs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: LayoutBuilder(
                builder: (context, c) => Hero(
                  tag: 'cover-${story.id}',
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: Radii.cardBr,
                      boxShadow: Shadows.card,
                    ),
                    child: Stack(
                      children: [
                        VinylCover(
                          seed: story.paletteSeed,
                          size: c.maxWidth,
                          radius: Radii.card,
                        ),
                        if (story.isInterview)
                          const Positioned(left: Space.xs, top: Space.xs, child: InterviewBadge()),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (p != null) ...[
              const SizedBox(height: Space.xs),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(value: p.fraction, minHeight: 3),
              ),
            ],
            const SizedBox(height: Space.s),
            Text(
              story.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 2),
            Text(
              story.byline,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: Space.xs),
            Row(
              children: [
                const Icon(
                  Icons.headphones_rounded,
                  size: 14,
                  color: AppColors.textFaint,
                ),
                const SizedBox(width: Space.xxs),
                Text(
                  p != null
                      ? 'Mancano ${formatMinutes(p.remaining)}'
                      : formatMinutes(story.duration),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class StoryCardSkeleton extends StatelessWidget {
  const StoryCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(Space.xxs),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: SkeletonBox(radius: Radii.card, height: double.infinity),
        ),
        const SizedBox(height: Space.s),
        const SkeletonBox(width: 120, height: 16),
        const SizedBox(height: Space.xs),
        const SkeletonBox(width: 80, height: 12),
      ],
    ),
  );
}

/// Card orizzontale di "Continua ad ascoltare".
class ContinueCard extends StatelessWidget {
  const ContinueCard({super.key, required this.progress});
  final ListeningProgress progress;

  @override
  Widget build(BuildContext context) {
    final s = progress.story;
    return Pressable(
      onTap: () => openStory(context, s),
      borderRadius: Radii.cardBr,
      semanticLabel:
          'Riprendi ${s.title}, mancano ${formatMinutes(progress.remaining)}',
      child: Container(
        width: 280,
        padding: const EdgeInsets.all(Space.s),
        decoration: BoxDecoration(
          color: AppColors.surface1,
          borderRadius: Radii.cardBr,
          border: Border.all(color: AppColors.outline),
        ),
        child: Row(
          children: [
            VinylCover(seed: s.paletteSeed, size: 60, radius: 14),
            const SizedBox(width: Space.s),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Mancano ${formatMinutes(progress.remaining)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: Space.xs),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: progress.fraction,
                      minHeight: 3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Space.xs),
            const Icon(
              Icons.play_circle_fill_rounded,
              color: AppColors.amber,
              size: 32,
            ),
          ],
        ),
      ),
    );
  }
}

/// Riga compatta di un racconto (pagina artista, linea del tempo).
class StoryRow extends StatelessWidget {
  const StoryRow({
    super.key,
    required this.story,
    this.showArtist = true,
    this.accent,
  });
  final StorySummary story;
  final bool showArtist;

  /// Colore del segno laterale (confronto tra due artisti).
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final sub = [
      if (showArtist && story.artist != null) story.artist!,
      if (story.year != null) '${story.year}',
      formatMinutes(story.duration),
    ].join(' · ');
    return Pressable(
      onTap: () => openStory(context, story),
      borderRadius: Radii.chipBr,
      semanticLabel: 'Ascolta ${story.title}, $sub',
      // Bordo uniforme (si può arrotondare) + barra colorata interna per il confronto.
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.surface1,
          borderRadius: Radii.chipBr,
          border: Border.all(color: AppColors.outline),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (accent != null) Container(width: 4, color: accent),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(Space.xs),
                  child: Row(
                    children: [
                      VinylCover(seed: story.paletteSeed, size: 48, radius: 10),
                      const SizedBox(width: Space.s),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                if (story.isInterview) ...[
                                  const Icon(Icons.forum_rounded, size: 14, color: AppColors.goldSoft),
                                  const SizedBox(width: Space.xxs),
                                ],
                                Flexible(
                                  child: Text(
                                    story.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.titleSmall,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              sub,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.play_circle_fill_rounded,
                        color: AppColors.amber,
                        size: 30,
                      ),
                      const SizedBox(width: Space.xxs),
                    ],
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
