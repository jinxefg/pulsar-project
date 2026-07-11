import 'package:flutter/material.dart';

/// Greppable on the served bundle — bump per deploy.
const kBuildStamp = 'Pulsar v0 · build 7';

/// Pulsar's palette: letters as cream paper against a night sky, with a
/// signal-gold accent — the pulse. Warm dark, not cold; blue-not-lavender.
abstract final class PPalette {
  /// The night — app background.
  static const night = Color(0xFF14161F);

  /// The top of the sky — the gradient deepens away from the ground.
  static const nightDeep = Color(0xFF0C0E16);

  /// A shade up from the night — cards, sheets, envelopes.
  static const dusk = Color(0xFF1E212E);

  /// Hairlines and dividers.
  static const seam = Color(0xFF303446);

  /// Body text on the night.
  static const starlight = Color(0xFFE8E4DA);

  /// Secondary text on the night.
  static const faded = Color(0xFF9A96A8);

  /// The signal — accent, seals, the arrival glow.
  static const pulse = Color(0xFFD8A85B);

  /// Letter paper — the writing surface and opened letters.
  static const paper = Color(0xFFF5EFE3);

  /// The top of a sheet, where the light lands.
  static const paperLit = Color(0xFFFBF7ED);

  /// The bottom of a sheet, falling toward shadow.
  static const paperShade = Color(0xFFECE3CF);

  /// The signal's gold, inked — dark enough to read on paper.
  static const pulseInk = Color(0xFF9A6E23);

  /// Ink on paper.
  static const ink = Color(0xFF2E2A24);

  /// Quiet ink on paper (datelines, hints).
  static const inkFaded = Color(0xFF7A7264);
}

ThemeData pulsarTheme() {
  final scheme = ColorScheme.dark(
    surface: PPalette.night,
    onSurface: PPalette.starlight,
    surfaceContainerLow: PPalette.dusk,
    surfaceContainer: PPalette.dusk,
    surfaceContainerHigh: PPalette.dusk,
    primary: PPalette.pulse,
    onPrimary: PPalette.night,
    secondary: PPalette.faded,
    onSecondary: PPalette.night,
    outline: PPalette.seam,
    outlineVariant: PPalette.seam,
    onSurfaceVariant: PPalette.faded,
  );

  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  return base.copyWith(
    scaffoldBackgroundColor: PPalette.night,
    appBarTheme: const AppBarTheme(
      // Transparent so the starfield behind each screen shows through.
      backgroundColor: Colors.transparent,
      foregroundColor: PPalette.starlight,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Lora',
        fontSize: 24,
        color: PPalette.starlight,
      ),
    ),
    cardTheme: CardThemeData(
      color: PPalette.dusk,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: PPalette.seam),
      ),
    ),
    dividerTheme: const DividerThemeData(color: PPalette.seam, thickness: 1),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: PPalette.dusk,
      indicatorColor: PPalette.pulse.withValues(alpha: 0.18),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? PPalette.pulse
              : PPalette.faded,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          color: states.contains(WidgetState.selected)
              ? PPalette.pulse
              : PPalette.faded,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: PPalette.pulse,
        foregroundColor: PPalette.night,
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: PPalette.dusk,
      contentTextStyle: TextStyle(color: PPalette.starlight),
    ),
  );
}

/// Serif style for anything written in the sender's voice.
const letterBody = TextStyle(
  fontFamily: 'Lora',
  fontSize: 17,
  height: 1.65,
  color: PPalette.ink,
);

/// "Jul 10, 2026" — hand-rolled so we don't carry intl for one format.
String prettyDate(DateTime d) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${months[d.month - 1]} ${d.day}, ${d.year}';
}

/// Whole days between two calendar dates, clock-of-day ignored. Compared
/// in UTC: a local-midnight difference across a DST change is 23 or 25
/// hours, and inDays would round a 184-day journey down to 183.
int daysBetween(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}

/// How far along its journey a letter is, 0 (just sealed) to 1 (arrived).
/// Same-day seal-and-arrive counts as a whole journey, not a zero-length one.
double transitProgress(DateTime written, DateTime deliverOn, DateTime now) {
  final total = daysBetween(written, deliverOn);
  if (total <= 0) return 1;
  return (daysBetween(written, now) / total).clamp(0.0, 1.0);
}
