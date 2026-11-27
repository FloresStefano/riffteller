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
  const Tag(this.label, {super.key, this.color = AppColors.gold, this.filled = false});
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
          style: AppText.overline(context, color: filled ? AppColors.onAmber : color).copyWith(fontSize: 10, letterSpacing: 1.2),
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
                    decoration: BoxDecoration(borderRadius: Radii.cardBr, boxShadow: Shadows.card),
                    child: VinylCover(seed: story.id, size: c.maxWidth, radius: Radii.card),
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
            Text(story.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 2),
            Text(story.byline, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: Space.xs),
            Row(
              children: [
                const Icon(Icons.headphones_rounded, size: 14, color: AppColors.textFaint),
                const SizedBox(width: Space.xxs),
                Text(
                  p != null ? 'Mancano ${formatMinutes(p.remaining)}' : formatMinutes(story.duration),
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
            AspectRatio(aspectRatio: 1, child: SkeletonBox(radius: Radii.card, height: double.infinity)),
            const SizedBox(height: Space.s),
            const SkeletonBox(width: 120, height: 16),
            const SizedBox(height: Space.xs),
            const SkeletonBox(width: 80, height: 12),
          ],
        ),
      );
}

/// Card grande "In evidenza": l'ultimo racconto pubblicato.
class FeaturedCard extends StatelessWidget {
  const FeaturedCard({super.key, required this.story, required this.onPlay});
  final StorySummary story;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final p = CoverPalettes.of(story.id);
    final wide = MediaQuery.sizeOf(context).width >= 600;
    final cover = wide ? 168.0 : 116.0;
    return Pressable(
      onTap: () => openStory(context, story, heroTag: 'featured-${story.id}'),
      borderRadius: BorderRadius.circular(Radii.sheet),
      scale: 0.985,
      semanticLabel: 'In evidenza: ${story.title}, ${story.byline}',
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.sheet),
          border: Border.all(color: AppColors.outline),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(AppColors.surface2, p[1], 0.35)!, AppColors.surface1],
          ),
          boxShadow: Shadows.glow(p[0], strength: 0.18, blur: 40),
        ),
        padding: const EdgeInsets.all(Space.l),
        child: Row(
          children: [
            Hero(
              tag: 'featured-${story.id}',
              child: VinylCover(seed: story.id, size: cover, radius: Radii.card),
            ),
            const SizedBox(width: Space.l),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(spacing: Space.xs, runSpacing: Space.xs, children: [
                    const Tag('Nuovo racconto', filled: true, color: AppColors.amber),
                    if (story.genre != null) Tag(story.genre!),
                  ]),
                  const SizedBox(height: Space.s),
                  Text(story.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: wide ? AppText.headline(context) : AppText.title(context)),
                  const SizedBox(height: Space.xxs),
                  Text('${story.byline} · ${formatMinutes(story.duration)}', maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium),
                  const SizedBox(height: Space.m),
                  FilledButton.icon(
                    onPressed: onPlay,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Ascolta'),
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 44), padding: const EdgeInsets.symmetric(horizontal: Space.m)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FeaturedSkeleton extends StatelessWidget {
  const FeaturedSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(Space.l),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.sheet),
          border: Border.all(color: AppColors.outline),
        ),
        child: const Row(
          children: [
            SkeletonBox(width: 116, height: 116, radius: Radii.card),
            SizedBox(width: Space.l),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 110, height: 16),
                  SizedBox(height: Space.s),
                  SkeletonBox(height: 22),
                  SizedBox(height: Space.xs),
                  SkeletonBox(width: 120, height: 14),
                  SizedBox(height: Space.m),
                  SkeletonBox(width: 140, height: 40, radius: Radii.pill),
                ],
              ),
            ),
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
      semanticLabel: 'Riprendi ${s.title}, mancano ${formatMinutes(progress.remaining)}',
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
            VinylCover(seed: s.id, size: 60, radius: 14),
            const SizedBox(width: Space.s),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text('Mancano ${formatMinutes(progress.remaining)}', style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: Space.xs),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(value: progress.fraction, minHeight: 3),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Space.xs),
            const Icon(Icons.play_circle_fill_rounded, color: AppColors.amber, size: 32),
          ],
        ),
      ),
    );
  }
}
