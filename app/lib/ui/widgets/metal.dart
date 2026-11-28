import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../tokens.dart';

/// Testo con riflesso metallico (rame → brace), come le scritte del logo.
class MetalText extends StatelessWidget {
  const MetalText(this.text, {super.key, required this.style, this.textAlign, this.maxLines});
  final String text;
  final TextStyle style;
  final TextAlign? textAlign;
  final int? maxLines;

  @override
  Widget build(BuildContext context) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => AppColors.metal.createShader(r),
        child: Text(
          text,
          textAlign: textAlign,
          maxLines: maxLines,
          overflow: maxLines == null ? null : TextOverflow.ellipsis,
          style: style.copyWith(
            color: Colors.white,
            shadows: [Shadow(color: AppColors.amber.withValues(alpha: 0.35), blurRadius: 18)],
          ),
        ),
      );
}

/// "Poster" di un artista: manifesto tipografico generato (nessuna immagine
/// originale). Colori stabili per artista, nome in caratteri da concerto.
class ArtistPoster extends StatelessWidget {
  const ArtistPoster({super.key, required this.artistId, required this.name, this.size = 64, this.radius, this.showName = false});
  final String artistId;
  final String name;
  final double size;
  final double? radius;

  /// Se true scrive il nome intero (poster grandi), altrimenti le iniziali.
  final bool showName;

  String get _initials {
    final words = name
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && !const {'the', 'i', 'gli', 'le', 'il', 'lo', 'la'}.contains(w.toLowerCase()))
        .toList();
    if (words.isEmpty) return name.isEmpty ? '?' : name[0].toUpperCase();
    return words.take(2).map((w) => w[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final p = CoverPalettes.of(artistId);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius ?? size * 0.18),
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: _PosterPainter(artistId, p)),
            Padding(
              padding: EdgeInsets.all(size * 0.1),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: MetalText(
                    showName ? name.toUpperCase() : _initials,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.oswald(
                      fontSize: showName ? size * 0.22 : size * 0.42,
                      fontWeight: FontWeight.w700,
                      height: 1,
                      letterSpacing: showName ? 1.5 : 0,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PosterPainter extends CustomPainter {
  _PosterPainter(this.seed, this.p);
  final String seed;
  final List<Color> p;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rnd = math.Random(seed.hashCode);
    // fondo: metallo scuro con alone colorato
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(AppColors.surface2, p[1], 0.7)!, AppColors.bg],
        ).createShader(rect),
    );
    final glowAt = Offset(size.width * (0.3 + rnd.nextDouble() * 0.4), size.height * 0.85);
    canvas.drawCircle(
      glowAt,
      size.shortestSide * 0.8,
      Paint()
        ..shader = RadialGradient(colors: [p[0].withValues(alpha: 0.45), p[0].withValues(alpha: 0)])
            .createShader(Rect.fromCircle(center: glowAt, radius: size.shortestSide * 0.8)),
    );
    // righe diagonali sottili, come metallo spazzolato
    final lines = Paint()
      ..color = Colors.white.withValues(alpha: 0.035)
      ..strokeWidth = math.max(0.5, size.width / 220);
    for (var x = -size.height; x < size.width; x += size.width / 14) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), lines);
    }
    // bordo inciso
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(size.width * 0.04), Radius.circular(size.width * 0.12)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.6, size.width / 120)
        ..color = p[0].withValues(alpha: 0.35),
    );
  }

  @override
  bool shouldRepaint(_PosterPainter old) => old.seed != seed;
}
