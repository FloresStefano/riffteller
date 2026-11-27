import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Palette da TV musicale anni '90: fondo quasi nero, aloni viola e blu,
/// accenti neon.
class RT {
  static const bg = Color(0xFF07060D);
  static const bgElevated = Color(0xFF12101E);
  static const glass = Color(0x14FFFFFF);
  static const glassBorder = Color(0x1FFFFFFF);
  static const text = Color(0xFFF5F3FF);
  static const textDim = Color(0xFF9C97B8);
  static const textFaint = Color(0xFF5A5672);

  static const magenta = Color(0xFFFF2BD6);
  static const violet = Color(0xFF8A5CFF);
  static const cyan = Color(0xFF00E5FF);
  static const lime = Color(0xFFB6FF3B);
  static const amber = Color(0xFFFFB020);

  static const neon = LinearGradient(
    colors: [magenta, violet, cyan],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static List<Color> paletteFor(String seed) {
    const palettes = [
      [magenta, violet],
      [violet, cyan],
      [cyan, lime],
      [amber, magenta],
      [magenta, cyan],
      [lime, violet],
    ];
    final h = seed.codeUnits.fold<int>(7, (a, c) => (a * 31 + c) & 0x7fffffff);
    return palettes[h % palettes.length];
  }

  static TextStyle display(double size, {Color color = text}) => GoogleFonts.bungee(
        fontSize: size,
        color: color,
        height: 1.05,
        letterSpacing: 0.5,
      );

  static ThemeData theme() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: GoogleFonts.outfit().fontFamily,
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.dark(
        primary: magenta,
        secondary: cyan,
        surface: bgElevated,
        onSurface: text,
      ),
    );
    final textTheme = base.textTheme.apply(bodyColor: text, displayColor: text);
    return base.copyWith(
      textTheme: textTheme,
      splashFactory: InkSparkle.splashFactory,
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xE60B0A14),
        indicatorColor: magenta.withValues(alpha: 0.18),
        labelTextStyle: WidgetStatePropertyAll(
          textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? magenta : textDim),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: glass,
        hintStyle: const TextStyle(color: textDim),
        prefixIconColor: textDim,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: violet, width: 1.2),
        ),
      ),
    );
  }
}

/// Sfondo con aloni sfumati, come nel riferimento.
class GlowBackground extends StatelessWidget {
  const GlowBackground({super.key, required this.child, this.colors});
  final Widget child;
  final List<Color>? colors;

  @override
  Widget build(BuildContext context) {
    final c = colors ?? const [RT.violet, RT.cyan];
    return DecoratedBox(
      decoration: const BoxDecoration(color: RT.bg),
      child: Stack(
        children: [
          Positioned(
            top: -160,
            left: -120,
            child: _Glow(color: c[0].withValues(alpha: 0.32), size: 420),
          ),
          Positioned(
            bottom: -200,
            right: -140,
            child: _Glow(color: c[1].withValues(alpha: 0.22), size: 480),
          ),
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
          ),
        ),
      );
}

/// Card in vetro smerigliato con bordo sottile.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 24,
    this.onTap,
  });
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return Material(
      color: RT.glass,
      shape: RoundedRectangleBorder(borderRadius: r, side: const BorderSide(color: RT.glassBorder)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}
