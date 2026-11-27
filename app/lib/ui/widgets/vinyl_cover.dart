import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tokens.dart';

/// Copertina generata: un vinile con etichetta colorata su fondo caldo.
/// Nessuna copertina originale (diritti). Se [spinning], il disco gira piano.
class VinylCover extends StatefulWidget {
  const VinylCover({
    super.key,
    required this.seed,
    this.size = 64,
    this.radius,
    this.spinning = false,
  });

  final String seed;
  final double size;
  final double? radius;
  final bool spinning;

  @override
  State<VinylCover> createState() => _VinylCoverState();
}

class _VinylCoverState extends State<VinylCover> with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 6));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(VinylCover old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final run = widget.spinning && !Motion.reduced(context);
    if (run && !_spin.isAnimating) _spin.repeat();
    if (!run && _spin.isAnimating) _spin.stop();
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CoverPalettes.of(widget.seed);
    final r = widget.radius ?? widget.size * 0.18;
    return ClipRRect(
      borderRadius: BorderRadius.circular(r),
      child: SizedBox.square(
        dimension: widget.size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: _SleevePainter(widget.seed, p)),
            Padding(
              padding: EdgeInsets.all(widget.size * 0.08),
              child: RotationTransition(
                turns: _spin,
                child: CustomPaint(painter: _DiscPainter(widget.seed, p)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fondo: copertina di cartone invecchiato con una venatura di colore.
class _SleevePainter extends CustomPainter {
  _SleevePainter(this.seed, this.p);
  final String seed;
  final List<Color> p;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(AppColors.surface2, p[1], 0.55)!, AppColors.surface1, Color.lerp(AppColors.bg, p[1], 0.4)!],
        ).createShader(rect),
    );
    // alone caldo dietro al disco
    canvas.drawCircle(
      rect.center,
      size.shortestSide * 0.55,
      Paint()
        ..shader = RadialGradient(colors: [p[0].withValues(alpha: 0.28), p[0].withValues(alpha: 0)])
            .createShader(Rect.fromCircle(center: rect.center, radius: size.shortestSide * 0.55)),
    );
  }

  @override
  bool shouldRepaint(_SleevePainter old) => old.seed != seed;
}

class _DiscPainter extends CustomPainter {
  _DiscPainter(this.seed, this.p);
  final String seed;
  final List<Color> p;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final rnd = math.Random(seed.hashCode);

    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF0A0806));
    // solchi
    final groove = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.5, r / 120);
    for (var i = 0; i < 14; i++) {
      groove.color = Colors.white.withValues(alpha: 0.035 + (i % 3) * 0.012);
      canvas.drawCircle(c, r * (0.42 + i * 0.04), groove);
    }
    // riflesso di luce
    final sheen = Paint()
      ..shader = SweepGradient(
        startAngle: rnd.nextDouble() * math.pi,
        colors: [Colors.transparent, Colors.white.withValues(alpha: 0.10), Colors.transparent, Colors.transparent],
        stops: const [0.0, 0.08, 0.18, 1.0],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r * 0.97, sheen);
    // etichetta
    final label = Rect.fromCircle(center: c, radius: r * 0.36);
    canvas.drawCircle(c, r * 0.36, Paint()..shader = RadialGradient(colors: [p[0], Color.lerp(p[0], p[1], 0.45)!]).createShader(label));
    canvas.drawCircle(
      c,
      r * 0.3,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.6, r / 90)
        ..color = AppColors.onAmber.withValues(alpha: 0.25),
    );
    // segno sull'etichetta, così la rotazione si vede
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r * 0.22),
      rnd.nextDouble() * math.pi * 2,
      1.1,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = math.max(1, r / 40)
        ..color = AppColors.onAmber.withValues(alpha: 0.45),
    );
    canvas.drawCircle(c, r * 0.045, Paint()..color = AppColors.bg);
  }

  @override
  bool shouldRepaint(_DiscPainter old) => old.seed != seed;
}
