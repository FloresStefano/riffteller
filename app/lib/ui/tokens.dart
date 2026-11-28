import 'package:flutter/material.dart';

/// Palette "forgia": antracite e grafite come il fondo del logo, rame e
/// bronzo come le scritte, fuoco come le scintille tra le chitarre, cromo
/// invecchiato per i dettagli. Contrasto testo/fondo ≥ 4.5:1 (AA), tranne
/// [textFaint], usato solo per dettagli non essenziali.
/// (I nomi amber/gold restano per compatibilità: amber = fuoco, gold = rame.)
abstract final class AppColors {
  static const bg = Color(0xFF0C0C0E);
  static const surface1 = Color(0xFF151518);
  static const surface2 = Color(0xFF1E1E22);
  static const surface3 = Color(0xFF2A2A2F);
  static const outline = Color(0x1FE8E6E3); // grigio chiaro al 12%
  static const outlineStrong = Color(0x40E8E6E3);

  static const amber = Color(0xFFFF8A2B); // fuoco: colore d'azione
  static const amberPressed = Color(0xFFE26F12);
  static const gold = Color(0xFFD08A55); // rame delle scritte
  static const goldSoft = Color(0xFFFFC27A); // brace
  static const chrome = Color(0xFFC9CCD1); // cromo invecchiato
  static const ampRed = Color(0xFFE5513C); // stato "in onda", errori

  static const text = Color(0xFFF3EFEA);
  static const textMuted = Color(0xFFB4AEA7);
  static const textFaint = Color(0xFF7B7670);
  static const onAmber = Color(0xFF1A0D04);

  static const scrim = Color(0xCC0C0C0E);

  /// Bagliore metallico per i titoli (rame → brace → rame).
  static const metal = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFD9A8), Color(0xFFE0975C), Color(0xFF9C5A2E)],
    stops: [0, 0.55, 1],
  );

  /// Colori per distinguere due artisti nella linea del tempo.
  static const compareA = Color(0xFFFF8A2B);
  static const compareB = Color(0xFF7FB2E5);
}

/// Spaziature su griglia da 4/8 pt.
abstract final class Space {
  static const xxs = 4.0;
  static const xs = 8.0;
  static const s = 12.0;
  static const m = 16.0;
  static const l = 20.0; // margine laterale delle pagine
  static const xl = 24.0;
  static const xxl = 32.0; // distanza tra sezioni
  static const xxxl = 48.0;

  static const page = EdgeInsets.symmetric(horizontal: l);
  static const maxContent = 1100.0;
  static const maxReading = 680.0;
}

abstract final class Radii {
  static const chip = 12.0;
  static const card = 20.0;
  static const sheet = 28.0;
  static const pill = 999.0;

  static final chipBr = BorderRadius.circular(chip);
  static final cardBr = BorderRadius.circular(card);
}

abstract final class Motion {
  static const fast = Duration(milliseconds: 150);
  static const medium = Duration(milliseconds: 250);
  static const slow = Duration(milliseconds: 400);
  static const curve = Curves.easeOutCubic;
  static const emphasized = Curves.easeInOutCubicEmphasized;

  /// Animazioni ridotte se l'utente lo chiede nelle impostazioni di sistema.
  static bool reduced(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}

abstract final class Shadows {
  static List<BoxShadow> glow(Color c, {double strength = 0.35, double blur = 32}) => [
        BoxShadow(color: c.withValues(alpha: strength), blurRadius: blur, spreadRadius: -8, offset: const Offset(0, 12)),
      ];

  static const card = [
    BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 10), spreadRadius: -8),
  ];
}

/// Tavolozze per copertine e poster: fuoco, rame, acciaio, ruggine, oro,
/// blu elettrico. Lo stesso artista ha sempre la stessa tavolozza.
abstract final class CoverPalettes {
  static const _all = [
    [Color(0xFFFF8A2B), Color(0xFF3A1606)], // fuoco
    [Color(0xFFD08A55), Color(0xFF2B1A10)], // rame
    [Color(0xFF9FB0C2), Color(0xFF1B222B)], // acciaio
    [Color(0xFFE5513C), Color(0xFF2A0D0A)], // ruggine
    [Color(0xFFE9C46A), Color(0xFF2E2410)], // oro
    [Color(0xFF6FA8DC), Color(0xFF0F1D2C)], // blu elettrico
  ];

  static List<Color> of(String seed) {
    final h = seed.codeUnits.fold<int>(7, (a, c) => (a * 31 + c) & 0x7fffffff);
    return _all[h % _all.length];
  }
}
