import 'package:flutter/material.dart';

import '../api/models.dart';
import '../screens/story_screen.dart';
import 'tokens.dart';

/// Apre il player completo con una transizione morbida (dissolvenza + leggero
/// scorrimento). La copertina usa un Hero tra lista e player.
/// [heroTag] deve essere unico nella pagina di partenza: la stessa storia
/// può comparire sia "in evidenza" sia nella griglia.
void openStory(BuildContext context, StorySummary s, {bool autoplay = false, String? heroTag}) {
  final reduced = Motion.reduced(context);
  Navigator.of(context).push(
    PageRouteBuilder(
      transitionDuration: reduced ? Duration.zero : Motion.slow,
      reverseTransitionDuration: reduced ? Duration.zero : Motion.medium,
      pageBuilder: (_, _, _) => StoryScreen(summary: s, autoplay: autoplay, heroTag: heroTag ?? 'cover-${s.id}'),
      transitionsBuilder: (_, a, _, child) {
        final curved = CurvedAnimation(parent: a, curve: Motion.curve);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.03), end: Offset.zero).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}
