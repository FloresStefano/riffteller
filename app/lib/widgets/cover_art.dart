import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// Copertina generata dall'id del racconto: vinile al neon su gradiente.
/// Nessuna immagine esterna, nessuna copertina originale.
class CoverArt extends StatelessWidget {
  const CoverArt({super.key, required this.seed, this.size = 64, this.radius = 16, this.label});
  final String seed;
  final double size;
  final double radius;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final p = RT.paletteFor(seed);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _CoverPainter(seed: seed, a: p[0], b: p[1]),
          child: label == null
              ? null
              : Center(
                  child: Padding(
                    padding: EdgeInsets.all(size * 0.08),
                    child: FittedBox(
                      child: Text(label!, style: RT.display(size * 0.2), textAlign: TextAlign.center),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _CoverPainter extends CustomPainter {
  _CoverPainter({required this.seed, required this.a, required this.b});
  final String seed;
  final Color a;
  final Color b;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(seed.hashCode);
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [Color.lerp(RT.bg, a, 0.55)!, RT.bg, Color.lerp(RT.bg, b, 0.6)!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(rect),
    );

    final c = Offset(size.width * (0.45 + rnd.nextDouble() * 0.1), size.height * (0.45 + rnd.nextDouble() * 0.1));
    final r = size.shortestSide * 0.42;

    // alone
    canvas.drawCircle(
      c,
      r * 1.1,
      Paint()
        ..shader = RadialGradient(colors: [a.withValues(alpha: 0.55), a.withValues(alpha: 0)]).createShader(
          Rect.fromCircle(center: c, radius: r * 1.1),
        ),
    );

    // vinile
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF0B0A12));
    final groove = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.6, size.shortestSide / 160);
    for (var i = 0; i < 9; i++) {
      groove.color = Color.lerp(a, b, i / 9)!.withValues(alpha: 0.18 + 0.05 * (i % 3));
      canvas.drawCircle(c, r * (0.42 + i * 0.065), groove);
    }

    // arco neon
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = size.shortestSide * 0.035
      ..shader = SweepGradient(colors: [a, b, a]).createShader(Rect.fromCircle(center: c, radius: r));
    final start = rnd.nextDouble() * math.pi * 2;
    canvas.drawArc(Rect.fromCircle(center: c, radius: r * 0.92), start, math.pi * (0.9 + rnd.nextDouble() * 0.6), false, arc);

    // etichetta
    canvas.drawCircle(c, r * 0.3, Paint()..shader = LinearGradient(colors: [a, b]).createShader(Rect.fromCircle(center: c, radius: r * 0.3)));
    canvas.drawCircle(c, r * 0.05, Paint()..color = RT.bg);
  }

  @override
  bool shouldRepaint(_CoverPainter old) => old.seed != seed;
}
