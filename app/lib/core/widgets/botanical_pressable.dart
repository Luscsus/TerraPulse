import 'package:material_ui/material_ui.dart';

import '../theme/botanical_motion.dart';

/// Haptic feedback strength triggered on a clean press release.
enum BotanicalHaptic { none, selection, light }

/// Wraps an interactive widget with a subtle tactile scale-down micro-interaction
/// and optional haptic feedback without interfering with inner [InkWell] taps
/// or parent scroll gestures.
///
/// Uses a non-competing [Listener] to track pointer press state and cancels
/// the pressed state if the pointer moves beyond a small drag threshold.
class BotanicalPressable extends StatefulWidget {
  const BotanicalPressable({
    required this.child,
    super.key,
    this.enabled = true,
    this.pressedScale = BotanicalMotion.pressedScale,
    this.haptic = BotanicalHaptic.selection,
  });

  final Widget child;
  final bool enabled;
  final double pressedScale;
  final BotanicalHaptic haptic;

  @override
  State<BotanicalPressable> createState() => _BotanicalPressableState();
}

class _BotanicalPressableState extends State<BotanicalPressable> {
  static const double _cancelMoveDistanceSquared = 18.0 * 18.0;

  bool _pressed = false;
  Offset? _downPosition;

  void _handlePointerDown(PointerDownEvent event) {
    if (!widget.enabled) {
      return;
    }
    _downPosition = event.position;
    if (!_pressed) {
      setState(() => _pressed = true);
    }
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (!_pressed || _downPosition == null) {
      return;
    }
    final delta = event.position - _downPosition!;
    if (delta.distanceSquared > _cancelMoveDistanceSquared) {
      _downPosition = null;
      setState(() => _pressed = false);
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    final wasCleanTap = _pressed;
    _downPosition = null;
    if (_pressed) {
      setState(() => _pressed = false);
    }
    if (wasCleanTap && widget.enabled) {
      _triggerHaptic();
    }
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    _downPosition = null;
    if (_pressed) {
      setState(() => _pressed = false);
    }
  }

  void _triggerHaptic() {
    switch (widget.haptic) {
      case BotanicalHaptic.none:
        return;
      case BotanicalHaptic.selection:
        BotanicalMotion.selectionHaptic();
      case BotanicalHaptic.light:
        BotanicalMotion.lightImpactHaptic();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) {
      return widget.child;
    }

    final reduceMotion = BotanicalMotion.reduceMotion(context);
    final targetScale = (_pressed && !reduceMotion) ? widget.pressedScale : 1.0;

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _handlePointerDown,
      onPointerMove: _handlePointerMove,
      onPointerUp: _handlePointerUp,
      onPointerCancel: _handlePointerCancel,
      child: AnimatedScale(
        scale: targetScale,
        duration: BotanicalMotion.duration(context, BotanicalMotion.micro),
        curve: BotanicalMotion.pressCurve,
        child: widget.child,
      ),
    );
  }
}
