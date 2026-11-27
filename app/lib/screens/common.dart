import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../theme.dart';
import '../widgets/cover_art.dart';
import '../widgets/waveform.dart';
import 'story_screen.dart';

const itMonths = [
  'gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno',
  'luglio', 'agosto', 'settembre', 'ottobre', 'novembre', 'dicembre',
];

String itDate(DateTime d) => '${d.day} ${itMonths[d.month - 1]}';

String errorText(Object e) => e is ApiException ? e.friendly : 'Qualcosa è andato storto.';

void openStory(BuildContext context, StorySummary s) {
  Navigator.of(context).push(
    PageRouteBuilder(
      pageBuilder: (_, _, _) => StoryScreen(summary: s),
      transitionsBuilder: (_, a, _, child) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.04), end: Offset.zero)
              .animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
          child: child,
        ),
      ),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 24, 4, 12),
        child: Row(
          children: [
            Expanded(
              child: Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            ),
            ?trailing,
          ],
        ),
      );
}

/// Riga di un racconto, come le tracce della playlist nel riferimento.
class StoryTile extends StatelessWidget {
  const StoryTile({super.key, required this.story});
  final StorySummary story;

  @override
  Widget build(BuildContext context) {
    final subtitle = story.type == StoryType.famousSong
        ? [story.artist, if (story.year != null) '${story.year}'].whereType<String>().join(' · ')
        : itDate(story.date);
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => openStory(context, story),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            Hero(tag: 'cover-${story.id}', child: CoverArt(seed: story.id, size: 54, radius: 14)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(story.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: RT.textDim)),
                ],
              ),
            ),
            Text(formatDuration(story.duration), style: const TextStyle(color: RT.textDim, fontFeatures: [FontFeature.tabularFigures()])),
            const SizedBox(width: 10),
            const _PlayDot(),
          ],
        ),
      ),
    );
  }
}

class _PlayDot extends StatelessWidget {
  const _PlayDot();
  @override
  Widget build(BuildContext context) => Container(
        width: 34,
        height: 34,
        decoration: const BoxDecoration(shape: BoxShape.circle, color: RT.glass),
        child: const Icon(Icons.play_arrow_rounded, size: 20),
      );
}

class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_tethering_error_rounded, color: RT.magenta, size: 36),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: RT.textDim)),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Riprova')),
          ],
        ),
      );
}

class NeonLoader extends StatelessWidget {
  const NeonLoader({super.key});
  @override
  Widget build(BuildContext context) => const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.5, color: RT.magenta)),
        ),
      );
}
