import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// Forma d'onda decorativa con avanzamento; trascinando si sposta l'audio.
class WaveformSeekBar extends StatefulWidget {
  const WaveformSeekBar({
    super.key,
    required this.seed,
    required this.position,
    required this.duration,
    required this.onSeek,
    this.height = 56,
  });

  final String seed;
  final Duration position;
  final Duration duration;
  final ValueChanged<Duration> onSeek;
  final double height;

  @override
  State<WaveformSeekBar> createState() => _WaveformSeekBarState();
}

class _WaveformSeekBarState extends State<WaveformSeekBar> {
  double? _drag;
  late List<double> _bars = _makeBars(widget.seed);

  static List<double> _makeBars(String seed) {
    final rnd = math.Random(seed.hashCode);
    return List.generate(64, (i) {
      final env = 0.45 + 0.55 * math.sin(math.pi * i / 63);
      return (0.18 + rnd.nextDouble() * 0.82) * env;
    });
  }

  @override
  void didUpdateWidget(WaveformSeekBar old) {
    super.didUpdateWidget(old);
    if (old.seed != widget.seed) _bars = _makeBars(widget.seed);
  }

  double get _fraction {
    if (_drag != null) return _drag!;
    final d = widget.duration.inMilliseconds;
    return d <= 0 ? 0 : (widget.position.inMilliseconds / d).clamp(0.0, 1.0);
  }

  void _update(Offset local, double width) => setState(() => _drag = (local.dx / width).clamp(0.0, 1.0));

  void _commit() {
    if (_drag == null) return;
    widget.onSeek(Duration(milliseconds: (widget.duration.inMilliseconds * _drag!).round()));
    setState(() => _drag = null);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      slider: true,
      label: 'Avanzamento',
      value: '${(_fraction * 100).round()}%',
      child: LayoutBuilder(
        builder: (context, c) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _update(d.localPosition, c.maxWidth),
          onTapUp: (_) => _commit(),
          onHorizontalDragStart: (d) => _update(d.localPosition, c.maxWidth),
          onHorizontalDragUpdate: (d) => _update(d.localPosition, c.maxWidth),
          onHorizontalDragEnd: (_) => _commit(),
          child: SizedBox(
            height: widget.height,
            width: double.infinity,
            child: CustomPaint(painter: _WavePainter(_bars, _fraction, RT.paletteFor(widget.seed))),
          ),
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.bars, this.fraction, this.colors);
  final List<double> bars;
  final double fraction;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final n = bars.length;
    final step = size.width / n;
    final w = step * 0.55;
    final played = Paint()
      ..shader = LinearGradient(colors: [colors[0], colors[1]]).createShader(Offset.zero & size);
    final rest = Paint()..color = RT.textFaint.withValues(alpha: 0.6);
    for (var i = 0; i < n; i++) {
      final h = bars[i] * size.height;
      final x = i * step + (step - w) / 2;
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, (size.height - h) / 2, w, h),
        Radius.circular(w / 2),
      );
      canvas.drawRRect(r, (i + 0.5) / n <= fraction ? played : rest);
    }
    // cursore
    final cx = fraction * size.width;
    canvas.drawCircle(Offset(cx, size.height / 2), 5, Paint()..color = Colors.white);
    canvas.drawCircle(
      Offset(cx, size.height / 2),
      10,
      Paint()..color = colors[0].withValues(alpha: 0.25),
    );
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.fraction != fraction || old.bars != bars;
}

String formatDuration(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}
