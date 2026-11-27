import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/models.dart';
import '../theme.dart';

/// Pulsanti verso la canzone originale: aprono l'app o il browser esterno.
/// Nessun audio della canzone originale passa da Riff Teller.
class ListenLinks extends StatelessWidget {
  const ListenLinks({super.key, required this.links});
  final SongLinks links;

  @override
  Widget build(BuildContext context) {
    final items = [
      if (links.apple != null) ('Apple Music', Icons.music_note_rounded, links.apple!, RT.magenta),
      if (links.youtube != null) ('YouTube Music', Icons.play_circle_fill_rounded, links.youtube!, const Color(0xFFFF3B3B)),
      if (links.spotify != null) ('Spotify', Icons.graphic_eq_rounded, links.spotify!, const Color(0xFF1ED760)),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10, left: 4),
          child: Text('La canzone originale', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: RT.textDim)),
        ),
        // Una riga che scorre in orizzontale: sul telefono lascia spazio al testo.
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (label, icon, url, color) in items) ...[
                _LinkChip(label: 'Ascolta su $label', icon: icon, color: color, url: url),
                const SizedBox(width: 10),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _LinkChip extends StatelessWidget {
  const _LinkChip({required this.label, required this.icon, required this.color, required this.url});
  final String label;
  final IconData icon;
  final Color color;
  final String url;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: RT.glass,
      shape: StadiumBorder(side: BorderSide(color: color.withValues(alpha: 0.5))),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(width: 4),
              const Icon(Icons.north_east_rounded, size: 14, color: RT.textDim),
            ],
          ),
        ),
      ),
    );
  }
}
