import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Centralized motion tokens, curves, spring physics, and accessibility helpers
/// for the TerraPulse "Botanical Precision" design system.
///
/// All interactive animations, route transitions, and ambient micro-motion
/// should derive their timing and curves from [BotanicalMotion] so motion feels
/// cohesive across the entire app and consistently respects reduced-motion
/// preferences (`MediaQuery.disableAnimationsOf`).
abstract final class BotanicalMotion {
  // ------------------------------------------------------------------ Durations
  static const Duration instant = Duration.zero;
  static const Duration micro = Duration(milliseconds: 120);
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration medium = Duration(milliseconds: 280);
  static const Duration slow = Duration(milliseconds: 420);
  static const Duration pulse = Duration(milliseconds: 2200);

  /// Delay between consecutive items in a [StaggeredEntrance] sequence.
  static const Duration staggerStep = Duration(milliseconds: 45);

  /// Upper clamp for stagger indices so long lists remain snappy.
  static const int maxStaggerIndex = 8;

  // -------------------------------------------------------------------- Curves
  /// Organic, crisp deceleration for entering elements and route transitions.
  static const Curve emphasizedDecelerate = Cubic(0.16, 1.0, 0.3, 1.0);

  /// Swift acceleration for exiting elements and reverse transitions.
  static const Curve emphasizedAccelerate = Cubic(0.3, 0.0, 0.8, 0.15);

  /// Smooth, natural easing for layout morphs and state changes.
  static const Curve organic = Cubic(0.22, 1.0, 0.36, 1.0);

  /// Tactile press-down / release easing.
  static const Curve pressCurve = Curves.easeOutCubic;

  // ------------------------------------------------------------ Spring Physics
  /// Soft spring used for physical return motion (e.g. 3D garden tilt reset).
  static const SpringDescription gentleSpring = SpringDescription(
    mass: 1.0,
    stiffness: 260.0,
    damping: 22.0,
  );

  /// Snappier spring for responsive UI controls and indicators.
  static const SpringDescription snappySpring = SpringDescription(
    mass: 1.0,
    stiffness: 420.0,
    damping: 28.0,
  );

  // --------------------------------------------------------------- Scale Tokens
  static const double pressedScale = 0.97;
  static const double subtlePressedScale = 0.985;

  // -------------------------------------------------- Accessibility & Testing
  /// Optional override used by widget tests to force ambient loops on or off.
  @visibleForTesting
  static bool? ambientLoopsOverride;

  /// Returns `true` when the user has enabled reduced motion in OS settings.
  static bool reduceMotion(BuildContext context) {
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  /// Resolves [normal] to [Duration.zero] when reduced motion is active.
  static Duration duration(BuildContext context, Duration normal) {
    return reduceMotion(context) ? instant : normal;
  }

  /// Computes a clamped staggered entrance delay for item [index].
  static Duration staggerDelay(BuildContext context, int index) {
    if (reduceMotion(context) || index <= 0) {
      return instant;
    }
    final clamped = index > maxStaggerIndex ? maxStaggerIndex : index;
    return staggerStep * clamped;
  }

  /// Whether continuous ambient loops (such as live telemetry pulse beacons)
  /// should actively tick in the given [context].
  ///
  /// Always disabled under reduced-motion preferences or inactive [TickerMode].
  /// Defaults to active on real devices (`WidgetsFlutterBinding`) and paused in
  /// automated widget tests unless overridden via [ambientLoopsOverride] or an
  /// explicit widget flag so `pumpAndSettle()` stays deterministic.
  static bool shouldRunAmbientLoop(BuildContext context) {
    if (reduceMotion(context)) {
      return false;
    }
    if (!TickerMode.valuesOf(context).enabled) {
      return false;
    }
    if (ambientLoopsOverride != null) {
      return ambientLoopsOverride!;
    }
    return WidgetsBinding.instance is WidgetsFlutterBinding;
  }

  // ------------------------------------------------------------------- Haptics
  static void selectionHaptic() {
    HapticFeedback.selectionClick();
  }

  static void lightImpactHaptic() {
    HapticFeedback.lightImpact();
  }
}
