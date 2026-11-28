import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'tokens.dart';

/// Tipografia: Oswald (condensato, da manifesto rock) per i titoli, Inter per
/// l'interfaccia, Lora (serif da lettura) per il testo dei racconti.
abstract final class AppText {
  static TextStyle brand(double size) => GoogleFonts.oswald(
        fontSize: size, color: AppColors.gold, fontWeight: FontWeight.w700, letterSpacing: 2);

  static TextStyle display(BuildContext c) => GoogleFonts.oswald(
        fontSize: 36, height: 1.05, fontWeight: FontWeight.w700, color: AppColors.text, letterSpacing: 0.3);

  static TextStyle headline(BuildContext c) => GoogleFonts.oswald(
        fontSize: 28, height: 1.1, fontWeight: FontWeight.w600, color: AppColors.text, letterSpacing: 0.3);

  static TextStyle title(BuildContext c) => GoogleFonts.oswald(
        fontSize: 21, height: 1.2, fontWeight: FontWeight.w600, color: AppColors.text, letterSpacing: 0.4);

  /// Etichetta di sezione: maiuscolo spaziato, piccolo.
  static TextStyle overline(BuildContext c, {Color color = AppColors.gold}) => GoogleFonts.inter(
        fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 1.6, color: color);

  /// Testo del racconto: serif da lettura, interlinea ampia.
  static TextStyle reading(BuildContext c) => GoogleFonts.lora(
        fontSize: 20, height: 1.6, fontWeight: FontWeight.w500, color: AppColors.textFaint);
}

ThemeData buildAppTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: GoogleFonts.inter().fontFamily,
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.amber,
      onPrimary: AppColors.onAmber,
      secondary: AppColors.gold,
      onSecondary: AppColors.onAmber,
      tertiary: AppColors.ampRed,
      surface: AppColors.surface1,
      onSurface: AppColors.text,
      surfaceContainerLowest: AppColors.bg,
      surfaceContainerLow: AppColors.surface1,
      surfaceContainer: AppColors.surface2,
      surfaceContainerHigh: AppColors.surface3,
      surfaceContainerHighest: AppColors.surface3,
      onSurfaceVariant: AppColors.textMuted,
      outline: AppColors.outlineStrong,
      outlineVariant: AppColors.outline,
      error: Color(0xFFE5806B),
    ),
  );

  final t = base.textTheme.apply(bodyColor: AppColors.text, displayColor: AppColors.text);
  final textTheme = t.copyWith(
    titleMedium: t.titleMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 16, height: 1.3),
    titleSmall: t.titleSmall?.copyWith(fontWeight: FontWeight.w600, fontSize: 14),
    bodyLarge: t.bodyLarge?.copyWith(fontSize: 16, height: 1.5),
    bodyMedium: t.bodyMedium?.copyWith(fontSize: 14, height: 1.45, color: AppColors.textMuted),
    bodySmall: t.bodySmall?.copyWith(fontSize: 12.5, color: AppColors.textMuted),
    labelLarge: t.labelLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 14, letterSpacing: 0.2),
    labelMedium: t.labelMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 12.5),
  );

  return base.copyWith(
    textTheme: textTheme,
    splashFactory: InkSparkle.splashFactory,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
    }),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.amber,
        foregroundColor: AppColors.onAmber,
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: Space.xl),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, letterSpacing: 0.2),
        shape: const StadiumBorder(),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.text,
        minimumSize: const Size(64, 48),
        side: const BorderSide(color: AppColors.outlineStrong),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: AppColors.amber, minimumSize: const Size(48, 48)),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: AppColors.text, minimumSize: const Size(48, 48)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface2,
      hintStyle: const TextStyle(color: AppColors.textFaint),
      prefixIconColor: AppColors.textMuted,
      suffixIconColor: AppColors.textMuted,
      contentPadding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.m),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(Radii.pill), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.pill),
        borderSide: const BorderSide(color: AppColors.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.pill),
        borderSide: const BorderSide(color: AppColors.amber, width: 1.4),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surface2,
      selectedColor: AppColors.amber,
      disabledColor: AppColors.surface1,
      side: const BorderSide(color: AppColors.outline),
      shape: RoundedRectangleBorder(borderRadius: Radii.chipBr),
      labelStyle: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w600, fontSize: 13.5),
      secondaryLabelStyle: const TextStyle(color: AppColors.onAmber, fontWeight: FontWeight.w700, fontSize: 13.5),
      padding: const EdgeInsets.symmetric(horizontal: Space.xs, vertical: Space.xxs),
      showCheckmark: false,
    ),
    sliderTheme: const SliderThemeData(
      trackHeight: 4,
      activeTrackColor: AppColors.amber,
      inactiveTrackColor: AppColors.surface3,
      thumbColor: AppColors.goldSoft,
      overlayColor: Color(0x29E3A94B),
      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 7),
      trackShape: RoundedRectSliderTrackShape(),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.amber, linearTrackColor: AppColors.surface3),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface1,
      showDragHandle: true,
      dragHandleColor: AppColors.outlineStrong,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.sheet))),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.surface3,
      contentTextStyle: TextStyle(color: AppColors.text),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.surface2,
      shape: RoundedRectangleBorder(borderRadius: Radii.chipBr),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: AppColors.surface3, borderRadius: BorderRadius.circular(8)),
      textStyle: const TextStyle(color: AppColors.text, fontSize: 12.5),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.outline, thickness: 1, space: 1),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface1,
      surfaceTintColor: Colors.transparent,
      indicatorColor: AppColors.amber.withValues(alpha: 0.16),
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: s.contains(WidgetState.selected) ? AppColors.amber : AppColors.textMuted,
          )),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? AppColors.amber : AppColors.textMuted),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: AppColors.surface1,
      indicatorColor: AppColors.amber.withValues(alpha: 0.16),
      selectedIconTheme: const IconThemeData(color: AppColors.amber),
      unselectedIconTheme: const IconThemeData(color: AppColors.textMuted),
      selectedLabelTextStyle: const TextStyle(color: AppColors.amber, fontWeight: FontWeight.w700, fontSize: 14),
      unselectedLabelTextStyle: const TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w600, fontSize: 14),
    ),
  );
}
