String formatDuration(Duration d) {
  final neg = d.isNegative;
  d = d.abs();
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  return '${neg ? '-' : ''}$m:${s.toString().padLeft(2, '0')}';
}

/// "4 min"
String formatMinutes(Duration d) {
  final m = (d.inSeconds / 60).round();
  return m <= 1 ? '1 min' : '$m min';
}

/// 1970 → "Anni '70", 2000 → "Anni 2000"
String decadeLabel(int decade) => decade >= 2000 ? 'Anni $decade' : "Anni '${(decade % 100).toString().padLeft(2, '0')}";

String capitalize(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
