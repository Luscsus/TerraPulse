import 'package:material_ui/material_ui.dart';

/// Color tokens for the "Botanical Precision" design system.
///
/// Matches `dokumentacija/stitch_export/DESIGN.md`.
abstract final class BotanicalColors {
  // Core Material 3 surface hierarchy
  static const Color surface = Color(0xFFF9F9FF);
  static const Color surfaceSoftCanvas = Color(0xFFF6F9F7);
  static const Color surfaceDim = Color(0xFFCFDAF2);
  static const Color surfaceBright = Color(0xFFF9F9FF);
  static const Color surfaceContainerLowest = Color(0xFFFFFFFF);
  static const Color surfaceContainerLow = Color(0xFFF0F3FF);
  static const Color surfaceContainer = Color(0xFFE7EEFF);
  static const Color surfaceContainerHigh = Color(0xFFDEE8FF);
  static const Color surfaceContainerHighest = Color(0xFFD8E3FB);

  // Neutral ink & outlines
  static const Color onSurface = Color(0xFF111C2D);
  static const Color neutralInk = Color(0xFF1E293B);
  static const Color onSurfaceVariant = Color(0xFF3F4941);
  static const Color mutedSlate = Color(0xFF64748B);
  static const Color placeholderSlate = Color(0xFF94A3B8);
  static const Color inverseSurface = Color(0xFF263143);
  static const Color inverseOnSurface = Color(0xFFECF1FF);
  static const Color outline = Color(0xFF6F7A70);
  static const Color outlineVariant = Color(0xFFBEC9BF);

  // Botanical washes & borders
  static const Color mintWash = Color(0xFFF1F8F4);
  static const Color mintHighlight = Color(0xFFE8F5E9);
  static const Color botanicalBorder = Color(0xFFD1E7DD);
  static const Color offlineBadgeSurface = Color(0xFFF1F5F9);
  static const Color offlineBadgeBorder = Color(0xFFCBD5E1);

  // Primary Botanical Green
  static const Color surfaceTint = Color(0xFF056D40);
  static const Color primary = Color(0xFF006037);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color primaryContainer = Color(0xFF1E7A4C);
  static const Color onPrimaryContainer = Color(0xFFADFFC9);
  static const Color inversePrimary = Color(0xFF81D9A2);
  static const Color primaryFixed = Color(0xFF9DF5BC);
  static const Color primaryFixedDim = Color(0xFF81D9A2);
  static const Color onPrimaryFixed = Color(0xFF002110);
  static const Color onPrimaryFixedVariant = Color(0xFF00522F);

  // Secondary Deep Green
  static const Color secondary = Color(0xFF2E6A41);
  static const Color deepForest = Color(0xFF14532D);
  static const Color onSecondary = Color(0xFFFFFFFF);
  static const Color secondaryContainer = Color(0xFFB1F2BE);
  static const Color onSecondaryContainer = Color(0xFF347047);
  static const Color secondaryFixed = Color(0xFFB1F2BE);
  static const Color secondaryFixedDim = Color(0xFF96D5A3);
  static const Color onSecondaryFixed = Color(0xFF00210D);
  static const Color onSecondaryFixedVariant = Color(0xFF12512C);

  // Tertiary Alert Amber
  static const Color tertiary = Color(0xFF834100);
  static const Color alertAmber = Color(0xFFE67E22);
  static const Color alertAmberSurface = Color(0xFFFFF3E0);
  static const Color onTertiary = Color(0xFFFFFFFF);
  static const Color tertiaryContainer = Color(0xFFA75500);
  static const Color onTertiaryContainer = Color(0xFFFFE9DC);
  static const Color tertiaryFixed = Color(0xFFFFDCC5);
  static const Color tertiaryFixedDim = Color(0xFFFFB783);
  static const Color onTertiaryFixed = Color(0xFF301400);
  static const Color onTertiaryFixedVariant = Color(0xFF713700);

  // Error
  static const Color error = Color(0xFFBA1A1A);
  static const Color onError = Color(0xFFFFFFFF);
  static const Color errorContainer = Color(0xFFFFDAD6);
  static const Color onErrorContainer = Color(0xFF93000A);

  /// Full Material 3 [ColorScheme] built from `DESIGN.md`.
  static const ColorScheme lightColorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: primary,
    onPrimary: onPrimary,
    primaryContainer: primaryContainer,
    onPrimaryContainer: onPrimaryContainer,
    primaryFixed: primaryFixed,
    primaryFixedDim: primaryFixedDim,
    onPrimaryFixed: onPrimaryFixed,
    onPrimaryFixedVariant: onPrimaryFixedVariant,
    secondary: secondary,
    onSecondary: onSecondary,
    secondaryContainer: secondaryContainer,
    onSecondaryContainer: onSecondaryContainer,
    secondaryFixed: secondaryFixed,
    secondaryFixedDim: secondaryFixedDim,
    onSecondaryFixed: onSecondaryFixed,
    onSecondaryFixedVariant: onSecondaryFixedVariant,
    tertiary: tertiary,
    onTertiary: onTertiary,
    tertiaryContainer: tertiaryContainer,
    onTertiaryContainer: onTertiaryContainer,
    tertiaryFixed: tertiaryFixed,
    tertiaryFixedDim: tertiaryFixedDim,
    onTertiaryFixed: onTertiaryFixed,
    onTertiaryFixedVariant: onTertiaryFixedVariant,
    error: error,
    onError: onError,
    errorContainer: errorContainer,
    onErrorContainer: onErrorContainer,
    surface: surface,
    onSurface: onSurface,
    surfaceDim: surfaceDim,
    surfaceBright: surfaceBright,
    surfaceContainerLowest: surfaceContainerLowest,
    surfaceContainerLow: surfaceContainerLow,
    surfaceContainer: surfaceContainer,
    surfaceContainerHigh: surfaceContainerHigh,
    surfaceContainerHighest: surfaceContainerHighest,
    onSurfaceVariant: onSurfaceVariant,
    outline: outline,
    outlineVariant: outlineVariant,
    shadow: deepForest,
    scrim: deepForest,
    inverseSurface: inverseSurface,
    onInverseSurface: inverseOnSurface,
    inversePrimary: inversePrimary,
    surfaceTint: surfaceTint,
  );
}

/// Semantic botanical colors not covered by standard [ColorScheme] slots.
@immutable
class BotanicalSemanticColors extends ThemeExtension<BotanicalSemanticColors> {
  const BotanicalSemanticColors({
    required this.mintWash,
    required this.mintHighlight,
    required this.botanicalBorder,
    required this.deepForest,
    required this.alertAmber,
    required this.alertAmberSurface,
    required this.mutedSlate,
    required this.offlineBadgeSurface,
    required this.offlineBadgeBorder,
  });

  static const BotanicalSemanticColors light = BotanicalSemanticColors(
    mintWash: BotanicalColors.mintWash,
    mintHighlight: BotanicalColors.mintHighlight,
    botanicalBorder: BotanicalColors.botanicalBorder,
    deepForest: BotanicalColors.deepForest,
    alertAmber: BotanicalColors.alertAmber,
    alertAmberSurface: BotanicalColors.alertAmberSurface,
    mutedSlate: BotanicalColors.mutedSlate,
    offlineBadgeSurface: BotanicalColors.offlineBadgeSurface,
    offlineBadgeBorder: BotanicalColors.offlineBadgeBorder,
  );

  final Color mintWash;
  final Color mintHighlight;
  final Color botanicalBorder;
  final Color deepForest;
  final Color alertAmber;
  final Color alertAmberSurface;
  final Color mutedSlate;
  final Color offlineBadgeSurface;
  final Color offlineBadgeBorder;

  @override
  BotanicalSemanticColors copyWith({
    Color? mintWash,
    Color? mintHighlight,
    Color? botanicalBorder,
    Color? deepForest,
    Color? alertAmber,
    Color? alertAmberSurface,
    Color? mutedSlate,
    Color? offlineBadgeSurface,
    Color? offlineBadgeBorder,
  }) {
    return BotanicalSemanticColors(
      mintWash: mintWash ?? this.mintWash,
      mintHighlight: mintHighlight ?? this.mintHighlight,
      botanicalBorder: botanicalBorder ?? this.botanicalBorder,
      deepForest: deepForest ?? this.deepForest,
      alertAmber: alertAmber ?? this.alertAmber,
      alertAmberSurface: alertAmberSurface ?? this.alertAmberSurface,
      mutedSlate: mutedSlate ?? this.mutedSlate,
      offlineBadgeSurface: offlineBadgeSurface ?? this.offlineBadgeSurface,
      offlineBadgeBorder: offlineBadgeBorder ?? this.offlineBadgeBorder,
    );
  }

  @override
  BotanicalSemanticColors lerp(
    covariant ThemeExtension<BotanicalSemanticColors>? other,
    double t,
  ) {
    if (other is! BotanicalSemanticColors) {
      return this;
    }
    return BotanicalSemanticColors(
      mintWash: Color.lerp(mintWash, other.mintWash, t) ?? mintWash,
      mintHighlight:
          Color.lerp(mintHighlight, other.mintHighlight, t) ?? mintHighlight,
      botanicalBorder:
          Color.lerp(botanicalBorder, other.botanicalBorder, t) ??
          botanicalBorder,
      deepForest: Color.lerp(deepForest, other.deepForest, t) ?? deepForest,
      alertAmber: Color.lerp(alertAmber, other.alertAmber, t) ?? alertAmber,
      alertAmberSurface:
          Color.lerp(alertAmberSurface, other.alertAmberSurface, t) ??
          alertAmberSurface,
      mutedSlate: Color.lerp(mutedSlate, other.mutedSlate, t) ?? mutedSlate,
      offlineBadgeSurface:
          Color.lerp(offlineBadgeSurface, other.offlineBadgeSurface, t) ??
          offlineBadgeSurface,
      offlineBadgeBorder:
          Color.lerp(offlineBadgeBorder, other.offlineBadgeBorder, t) ??
          offlineBadgeBorder,
    );
  }
}

/// Convenience accessor for [BotanicalSemanticColors] from [BuildContext].
extension BotanicalThemeContext on BuildContext {
  BotanicalSemanticColors get botanicalColors =>
      Theme.of(this).extension<BotanicalSemanticColors>() ??
      BotanicalSemanticColors.light;
}
