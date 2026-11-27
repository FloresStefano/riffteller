import 'package:flutter/material.dart';

import '../tokens.dart';

/// Pulsante play/pausa con passaggio animato tra le due icone e un anello
/// di caricamento quando l'audio sta arrivando.
class PlayButton extends StatefulWidget {
  const PlayButton({
    super.key,
    required this.playing,
    required this.onPressed,
    this.busy = false,
    this.size = 72,
    this.filled = true,
  });

  final bool playing;
  final bool busy;
  final VoidCallback onPressed;
  final double size;
  final bool filled;

  @override
  State<PlayButton> createState() => _PlayButtonState();
}

class _PlayButtonState extends State<PlayButton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Motion.medium, value: widget.playing ? 1 : 0);

  @override
  void didUpdateWidget(PlayButton old) {
    super.didUpdateWidget(old);
    if (old.playing != widget.playing) {
      widget.playing ? _c.forward() : _c.reverse();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fg = widget.filled ? AppColors.onAmber : AppColors.text;
    return Semantics(
      button: true,
      label: widget.playing ? 'Pausa' : 'Riproduci',
      child: Tooltip(
        message: widget.playing ? 'Pausa' : 'Riproduci',
        child: SizedBox.square(
          dimension: widget.size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Material(
                color: widget.filled ? AppColors.amber : Colors.transparent,
                shape: const CircleBorder(),
                elevation: 0,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: widget.onPressed,
                  child: SizedBox.square(
                    dimension: widget.size,
                    child: Center(
                      child: AnimatedIcon(
                        icon: AnimatedIcons.play_pause,
                        progress: _c,
                        color: fg,
                        size: widget.size * (widget.filled ? 0.46 : 0.6),
                      ),
                    ),
                  ),
                ),
              ),
              if (widget.busy)
                IgnorePointer(
                  child: SizedBox.square(
                    dimension: widget.size - 4,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: widget.filled ? AppColors.goldSoft : AppColors.amber,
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
