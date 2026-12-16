import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Unified Phosphor iconography registry for TerraPulse ("Botanical Precision").
///
/// Centralizing icons ensures consistent stroke weight, clear active/inactive
/// visual states (`Regular` vs `Fill`), and zero semantic collisions (such as
/// Settings vs. Filter).
abstract final class BotanicalIcons {
  // --------------------------------------------------------- Bottom Navigation
  static const IconData garden = PhosphorIconsRegular.plant;
  static const IconData gardenActive = PhosphorIconsFill.plant;

  static const IconData plants = PhosphorIconsRegular.pottedPlant;
  static const IconData plantsActive = PhosphorIconsFill.pottedPlant;

  static const IconData settings = PhosphorIconsRegular.gearSix;
  static const IconData settingsActive = PhosphorIconsFill.gearSix;

  static const IconData add = PhosphorIconsBold.plus;

  // --------------------------------------------------------- App Bar & Chrome
  static const IconData brandLeaf = PhosphorIconsFill.leaf;
  static const IconData notifications = PhosphorIconsRegular.bell;
  static const IconData notificationsAlert = PhosphorIconsRegular.bellRinging;
  static const IconData profile = PhosphorIconsRegular.user;

  // ------------------------------------------------------- List & Action Icons
  static const IconData search = PhosphorIconsRegular.magnifyingGlass;
  static const IconData close = PhosphorIconsBold.x;
  static const IconData filter = PhosphorIconsRegular.slidersHorizontal;
  static const IconData chevronRight = PhosphorIconsBold.caretRight;

  // --------------------------------------------------------- Botanical Accents
  static const IconData waterDrop = PhosphorIconsFill.drop;
  static const IconData sun = PhosphorIconsRegular.sun;
  static const IconData mist = PhosphorIconsRegular.wind;
  static const IconData streakFlame = PhosphorIconsFill.flame;
  static const IconData sparkle = PhosphorIconsFill.sparkle;
}
