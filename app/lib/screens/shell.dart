import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../ui/nav_controller.dart';
import '../ui/tokens.dart';
import '../ui/widgets/brand.dart';
import '../ui/widgets/mini_player.dart';
import 'artists_screen.dart';
import 'home_screen.dart';
import 'timeline_screen.dart';

const _destinations = [
  (AppTab.scopri, Icons.explore_outlined, Icons.explore_rounded, 'Scopri'),
  (AppTab.artisti, Icons.mic_none_rounded, Icons.mic_rounded, 'Artisti'),
  (AppTab.tempo, Icons.timeline_outlined, Icons.timeline_rounded, 'Linea del tempo'),
];

/// Struttura principale: tre sezioni con menù sempre visibile.
/// Telefono: barra in basso. Computer (≥ 900 px): colonna a sinistra.
/// Il mini-player resta sopra a tutto, in basso.
class AppShell extends StatelessWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context) {
    final nav = AppScope.of(context).nav;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return ListenableBuilder(
      listenable: nav,
      builder: (context, _) {
        final index = nav.tab.index;
        final pages = IndexedStack(
          index: index,
          children: const [HomeScreen(), ArtistsScreen(), TimelineScreen()],
        );

        if (wide) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  extended: MediaQuery.sizeOf(context).width >= 1200,
                  minExtendedWidth: 220,
                  selectedIndex: index,
                  onDestinationSelected: (i) => nav.go(AppTab.values[i]),
                  leading: Padding(
                    padding: const EdgeInsets.symmetric(vertical: Space.m),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(Radii.chip),
                      child: const Image(image: logoImage, width: 56, height: 56, semanticLabel: 'Riff Teller'),
                    ),
                  ),
                  destinations: [
                    for (final (_, icon, selected, label) in _destinations)
                      NavigationRailDestination(icon: Icon(icon), selectedIcon: Icon(selected), label: Text(label)),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: pages),
              ],
            ),
            bottomNavigationBar: const MiniPlayer(),
          );
        }

        return Scaffold(
          body: pages,
          bottomNavigationBar: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const MiniPlayer(safeBottom: false),
              NavigationBar(
                selectedIndex: index,
                onDestinationSelected: (i) => nav.go(AppTab.values[i]),
                destinations: [
                  for (final (_, icon, selected, label) in _destinations)
                    NavigationDestination(icon: Icon(icon), selectedIcon: Icon(selected), label: label),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
