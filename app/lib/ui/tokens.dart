import 'package:flutter/material.dart';

/// Palette "valvole e carta": nero caffè, legno, ambra e oro antico, crema.
/// Ripresa dal logo di Riff Teller. Contrasto testo/fondo ≥ 4.5:1 (AA),
/// tranne [textFaint], usato solo per dettagli non essenziali.
abstract final class AppColors {
  static const bg = Color(0xFF0E0B08);
  static const surface1 = Color(0xFF17120D);
  static const surface2 = Color(0xFF211A13);
  static const surface3 = Color(0xFF2C2319);
  static const outline = Color(0x2EF2E6D0); // crema al 18%
  static const outlineStrong = Color(0x52F2E6D0);

  static const amber = Color(0xFFE3A94B); // colore d'azione
  static const amberPressed = Color(0xFFC98F33);
  static const gold = Color(0xFFC9963F);
  static const goldSoft = Color(0xFFF0CB80);
  static const ampRed = Color(0xFFC4573A); // stato "in onda"

  static const text = Color(0xFFF2E6D0); // crema, non bianco puro
  static const textMuted = Color(0xFFBCAB91);
  static const textFaint = Color(0xFF85745E);
  static const onAmber = Color(0xFF1A1208);

  static const scrim = Color(0xCC0E0B08);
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

/// Tavolozze calde per le copertine generate (vinile su etichetta colorata).
abstract final class CoverPalettes {
  static const _all = [
    [Color(0xFFE3A94B), Color(0xFF7A4A1C)], // ambra / tabacco
    [Color(0xFFC4573A), Color(0xFF4A1F14)], // rosso amplificatore
    [Color(0xFFD9C08C), Color(0xFF5B4A2C)], // carta / sabbia
    [Color(0xFF8FA37A), Color(0xFF2F3A24)], // verde salvia
    [Color(0xFFB98A5E), Color(0xFF3E2A19)], // legno
    [Color(0xFF7F95A8), Color(0xFF26313B)], // blu acciaio
  ];

  static List<Color> of(String seed) {
    final h = seed.codeUnits.fold<int>(7, (a, c) => (a * 31 + c) & 0x7fffffff);
    return _all[h % _all.length];
  }
}
