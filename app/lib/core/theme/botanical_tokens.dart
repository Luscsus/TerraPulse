import 'package:material_ui/material_ui.dart';

import 'botanical_colors.dart';

/// Spacing, corner radius, and elevation tokens from `DESIGN.md`.
abstract final class BotanicalTokens {
  // Spacing rhythm (multiples of 4px)
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 16;
  static const double spaceLg = 24;
  static const double spaceXl = 32;

  static const double screenPadding = 16;
  static const double cardPadding = 20;
  static const double cardPaddingLarge = 24;

  // Corner radii (Level 2 roundedness)
  static const double radiusSm = 4;
  static const double radiusDefault = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 16;
  static const double radiusXl = 24;
  static const double radiusFull = 9999;

  static const BorderRadius borderRadiusSm = BorderRadius.all(
    Radius.circular(radiusSm),
  );
  static const BorderRadius borderRadiusDefault = BorderRadius.all(
    Radius.circular(radiusDefault),
  );
  static const BorderRadius borderRadiusMd = BorderRadius.all(
    Radius.circular(radiusMd),
  );
  static const BorderRadius borderRadiusLg = BorderRadius.all(
    Radius.circular(radiusLg),
  );
  static const BorderRadius borderRadiusXl = BorderRadius.all(
    Radius.circular(radiusXl),
  );
  static const BorderRadius borderRadiusPill = BorderRadius.all(
    Radius.circular(radiusFull),
  );

  // Botanical ambient shadows (`DESIGN.md` Elevation & Depth)
  static const List<BoxShadow> baseCardShadow = [
    BoxShadow(
      color: Color(0x0D14532D), // rgba(20, 83, 45, 0.05)
      blurRadius: 8,
      spreadRadius: -2,
      offset: Offset(0, 2),
    ),
  ];

  static const List<BoxShadow> floatingModalShadow = [
    BoxShadow(
      color: Color(0x1414532D), // rgba(20, 83, 45, 0.08)
      blurRadius: 32,
      spreadRadius: -4,
      offset: Offset(0, 12),
    ),
    BoxShadow(
      color: Color(0x0A14532D), // rgba(20, 83, 45, 0.04)
      blurRadius: 12,
      spreadRadius: -2,
      offset: Offset(0, 4),
    ),
  ];

  static const List<BoxShadow> primaryHaloShadow = [
    BoxShadow(
      color: Color(0x331E7A4C), // soft botanical green halo
      blurRadius: 16,
      spreadRadius: -2,
      offset: Offset(0, 6),
    ),
  ];

  static const Color scrimColor = Color(0x5914532D); // rgba(20, 83, 45, 0.35)

  static const BorderSide cardBorderSide = BorderSide(
    color: BotanicalColors.botanicalBorder,
    width: 1,
  );
}
