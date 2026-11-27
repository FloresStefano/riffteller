import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens.dart';

/// Superficie toccabile che si rimpicciolisce leggermente alla pressione e dà
/// un feedback aptico leggero su mobile. Rispetta "riduci movimento".
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    required this.onTap,
    this.borderRadius,
    this.semanticLabel,
    this.scale = 0.97,
  });

  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;
  final String? semanticLabel;
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final reduced = Motion.reduced(context);
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: AnimatedScale(
        scale: _down && !reduced ? widget.scale : 1,
        duration: Motion.fast,
        curve: Motion.curve,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: widget.borderRadius,
            onTap: widget.onTap == null
                ? null
                : () {
                    if (!kIsWeb) HapticFeedback.selectionClick();
                    widget.onTap!();
                  },
            onHighlightChanged: _set,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
