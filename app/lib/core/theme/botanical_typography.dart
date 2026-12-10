import 'package:material_ui/material_ui.dart';

import 'botanical_colors.dart';

/// Typography scale for "Botanical Precision" (`Plus Jakarta Sans` + `Inter`).
///
/// Matches `dokumentacija/stitch_export/DESIGN.md`.
abstract final class BotanicalTypography {
  static const String displayFontFamily = 'PlusJakartaSans';
  static const String bodyFontFamily = 'Inter';

  static const TextTheme textTheme = TextTheme(
    displayLarge: TextStyle(
      fontFamily: displayFontFamily,
      fontSize: 40,
      fontWeight: FontWeight.w700,
      height: 48 / 40,
      letterSpacing: -0.8,
      color: BotanicalColors.onSurface,
    ),
    headlineLarge: TextStyle(
      fontFamily: displayFontFamily,
      fontSize: 26,
      fontWeight: FontWeight.w700,
      height: 34 / 26,
      letterSpacing: -0.26,
      color: BotanicalColors.onSurface,
    ),
    headlineMedium: TextStyle(
      fontFamily: displayFontFamily,
      fontSize: 22,
      fontWeight: FontWeight.w600,
      height: 28 / 22,
      color: BotanicalColors.onSurface,
    ),
    headlineSmall: TextStyle(
      fontFamily: displayFontFamily,
      fontSize: 18,
      fontWeight: FontWeight.w600,
      height: 24 / 18,
      color: BotanicalColors.onSurface,
    ),
    titleLarge: TextStyle(
      fontFamily: displayFontFamily,
      fontSize: 20,
      fontWeight: FontWeight.w700,
      height: 26 / 20,
      color: BotanicalColors.onSurface,
    ),
    titleMedium: TextStyle(
      fontFamily: displayFontFamily,
      fontSize: 16,
      fontWeight: FontWeight.w600,
      height: 22 / 16,
      color: BotanicalColors.onSurface,
    ),
    titleSmall: TextStyle(
      fontFamily: bodyFontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 20 / 14,
      color: BotanicalColors.onSurface,
    ),
    bodyLarge: TextStyle(
      fontFamily: bodyFontFamily,
      fontSize: 16,
      fontWeight: FontWeight.w400,
      height: 24 / 16,
      color: BotanicalColors.onSurface,
    ),
    bodyMedium: TextStyle(
      fontFamily: bodyFontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 20 / 14,
      color: BotanicalColors.onSurfaceVariant,
    ),
    bodySmall: TextStyle(
      fontFamily: bodyFontFamily,
      fontSize: 12,
      fontWeight: FontWeight.w400,
      height: 16 / 12,
      color: BotanicalColors.mutedSlate,
    ),
    labelLarge: TextStyle(
      fontFamily: bodyFontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 20 / 14,
      letterSpacing: 0.14,
      color: BotanicalColors.onSurface,
    ),
    labelMedium: TextStyle(
      fontFamily: bodyFontFamily,
      fontSize: 12,
      fontWeight: FontWeight.w600,
      height: 16 / 12,
      letterSpacing: 0.24,
      color: BotanicalColors.onSurfaceVariant,
    ),
    labelSmall: TextStyle(
      fontFamily: bodyFontFamily,
      fontSize: 10,
      fontWeight: FontWeight.w600,
      height: 12 / 10,
      letterSpacing: 0.4,
      color: BotanicalColors.onSurfaceVariant,
    ),
  );

  /// Style helper enabling tabular lining numerals (`tnum`) for live telemetry.
  static TextStyle tabular(TextStyle base) =>
      base.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  /// Italic botanical species name style (e.g. *Monstera deliciosa*).
  static const TextStyle speciesItalic = TextStyle(
    fontFamily: bodyFontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    fontStyle: FontStyle.italic,
    height: 18 / 13,
    color: BotanicalColors.mutedSlate,
  );
}
