import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/botanical_motion.dart';

/// Custom GoRouter page transition builders aligned with [BotanicalMotion].
abstract final class BotanicalPageTransitions {
  /// Subtle horizontal shared-axis slide + fade + scale for drill-down screens
  /// such as Plant Details (`/plants/:id`).
  static CustomTransitionPage<T> sharedAxisHorizontal<T>({
    required LocalKey key,
    required Widget child,
    String? name,
  }) {
    return CustomTransitionPage<T>(
      key: key,
      name: name,
      child: child,
      transitionDuration: BotanicalMotion.medium,
      reverseTransitionDuration: BotanicalMotion.fast,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (BotanicalMotion.reduceMotion(context)) {
          return child;
        }
        final curved = CurvedAnimation(
          parent: animation,
          curve: BotanicalMotion.emphasizedDecelerate,
          reverseCurve: BotanicalMotion.emphasizedAccelerate,
        );
        final slide = Tween<Offset>(
          begin: const Offset(0.06, 0),
          end: Offset.zero,
        ).animate(curved);
        final scale = Tween<double>(begin: 0.985, end: 1.0).animate(curved);

        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: slide,
            child: ScaleTransition(scale: scale, child: child),
          ),
        );
      },
    );
  }

  /// Crisp upward modal rise + fade for creation/onboarding flows such as
  /// the Add Sensor & Plant Wizard (`/add-plant`).
  static CustomTransitionPage<T> modalSlideUp<T>({
    required LocalKey key,
    required Widget child,
    String? name,
  }) {
    return CustomTransitionPage<T>(
      key: key,
      name: name,
      child: child,
      transitionDuration: BotanicalMotion.medium,
      reverseTransitionDuration: BotanicalMotion.fast,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (BotanicalMotion.reduceMotion(context)) {
          return child;
        }
        final curved = CurvedAnimation(
          parent: animation,
          curve: BotanicalMotion.emphasizedDecelerate,
          reverseCurve: BotanicalMotion.emphasizedAccelerate,
        );
        final slide = Tween<Offset>(
          begin: const Offset(0, 0.08),
          end: Offset.zero,
        ).animate(curved);

        return FadeTransition(
          opacity: curved,
          child: SlideTransition(position: slide, child: child),
        );
      },
    );
  }
}
