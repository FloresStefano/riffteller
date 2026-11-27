import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../theme.dart';
import '../widgets/cover_art.dart';
import 'common.dart';
import 'famous_screen.dart';
import 'today_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: GlowBackground(
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: IndexedStack(index: _tab, children: const [TodayScreen(), FamousScreen()]),
            ),
          ),
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _MiniPlayer(),
          NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month_rounded), label: 'Accadde oggi'),
              NavigationDestination(icon: Icon(Icons.album_outlined), selectedIcon: Icon(Icons.album_rounded), label: 'Famous Song'),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniPlayer extends StatelessWidget {
  const _MiniPlayer();

  @override
  Widget build(BuildContext context) {
    final pb = AppScope.of(context).playback;
    return ListenableBuilder(
      listenable: pb,
      builder: (context, _) {
        final st = pb.story;
        if (st == null) return const SizedBox.shrink();
        final s = st.summary;
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 736),
            child: GlassCard(
              padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
              radius: 20,
              onTap: () => openStory(context, s),
              child: Row(
                children: [
                  CoverArt(seed: s.id, size: 42, radius: 12),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(s.artist ?? 'Accadde oggi', maxLines: 1, style: const TextStyle(color: RT.textDim, fontSize: 12)),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: pb.toggle,
                    icon: Icon(pb.playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                    tooltip: pb.playing ? 'Pausa' : 'Riproduci',
                  ),
                  IconButton(onPressed: pb.close, icon: const Icon(Icons.close_rounded, color: RT.textDim), tooltip: 'Chiudi'),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
