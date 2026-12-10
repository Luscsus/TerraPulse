import 'package:material_ui/material_ui.dart';

import 'botanical_colors.dart';
import 'botanical_tokens.dart';
import 'botanical_typography.dart';

/// Complete Material 3 theme for TerraPulse ("Botanical Precision").
abstract final class BotanicalTheme {
  static ThemeData get light {
    const colorScheme = BotanicalColors.lightColorScheme;

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: BotanicalColors.surface,
      fontFamily: BotanicalTypography.bodyFontFamily,
      textTheme: BotanicalTypography.textTheme,
      extensions: const [BotanicalSemanticColors.light],
      appBarTheme: AppBarTheme(
        backgroundColor: BotanicalColors.surface,
        foregroundColor: BotanicalColors.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: BotanicalTypography.textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: BotanicalColors.surfaceContainerLowest,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BotanicalTokens.borderRadiusLg,
          side: BotanicalTokens.cardBorderSide,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return BotanicalColors.outlineVariant.withValues(alpha: 0.45);
            }
            if (states.contains(WidgetState.pressed) ||
                states.contains(WidgetState.hovered)) {
              return BotanicalColors.deepForest;
            }
            return BotanicalColors.primaryContainer;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return BotanicalColors.mutedSlate;
            }
            return BotanicalColors.onPrimary;
          }),
          minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          ),
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BotanicalTokens.borderRadiusPill,
            ),
          ),
          textStyle: WidgetStatePropertyAll(
            BotanicalTypography.textTheme.labelLarge,
          ),
          elevation: const WidgetStatePropertyAll(0),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          foregroundColor: const WidgetStatePropertyAll(
            BotanicalColors.primaryContainer,
          ),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.pressed) ||
                states.contains(WidgetState.hovered)) {
              return BotanicalColors.mintWash;
            }
            return Colors.transparent;
          }),
          side: const WidgetStatePropertyAll(
            BorderSide(color: BotanicalColors.primaryContainer, width: 1.5),
          ),
          minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          ),
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BotanicalTokens.borderRadiusDefault,
            ),
          ),
          textStyle: WidgetStatePropertyAll(
            BotanicalTypography.textTheme.labelLarge,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: BotanicalColors.primary,
          textStyle: BotanicalTypography.textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: BotanicalColors.surfaceContainerLowest,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        hintStyle: BotanicalTypography.textTheme.bodyMedium?.copyWith(
          color: BotanicalColors.placeholderSlate,
        ),
        helperStyle: BotanicalTypography.textTheme.bodySmall?.copyWith(
          color: BotanicalColors.mutedSlate,
        ),
        border: const OutlineInputBorder(
          borderRadius: BotanicalTokens.borderRadiusDefault,
          borderSide: BorderSide(color: BotanicalColors.botanicalBorder),
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: BotanicalTokens.borderRadiusDefault,
          borderSide: BorderSide(color: BotanicalColors.botanicalBorder),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: BotanicalTokens.borderRadiusDefault,
          borderSide: BorderSide(
            color: BotanicalColors.primaryContainer,
            width: 2,
          ),
        ),
        errorBorder: const OutlineInputBorder(
          borderRadius: BotanicalTokens.borderRadiusDefault,
          borderSide: BorderSide(color: BotanicalColors.error),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: BotanicalColors.surfaceContainerLow,
        selectedColor: BotanicalColors.primary,
        labelStyle: BotanicalTypography.textTheme.labelMedium,
        secondaryLabelStyle: BotanicalTypography.textTheme.labelMedium
            ?.copyWith(color: BotanicalColors.onPrimary),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: const RoundedRectangleBorder(
          borderRadius: BotanicalTokens.borderRadiusPill,
          side: BorderSide.none,
        ),
        showCheckmark: false,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return BotanicalColors.onPrimary;
          }
          return BotanicalColors.mutedSlate;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return BotanicalColors.primaryContainer;
          }
          return BotanicalColors.offlineBadgeSurface;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.transparent;
          }
          return BotanicalColors.botanicalBorder;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        side: const BorderSide(
          color: BotanicalColors.botanicalBorder,
          width: 1.5,
        ),
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return BotanicalColors.primaryContainer;
          }
          return Colors.transparent;
        }),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: BotanicalColors.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: BotanicalTokens.scrimColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(BotanicalTokens.radiusXl),
          ),
        ),
        showDragHandle: true,
        dragHandleColor: BotanicalColors.offlineBadgeBorder,
        dragHandleSize: Size(36, 4),
      ),
      dividerTheme: const DividerThemeData(
        color: BotanicalColors.botanicalBorder,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: BotanicalColors.inverseSurface,
        contentTextStyle: BotanicalTypography.textTheme.bodyMedium?.copyWith(
          color: BotanicalColors.inverseOnSurface,
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: BotanicalTokens.borderRadiusMd,
        ),
      ),
    );
  }
}
