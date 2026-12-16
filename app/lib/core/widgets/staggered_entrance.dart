import 'package:material_ui/material_ui.dart';

import '../theme/botanical_motion.dart';

/// Smooth fade + gentle upward translation entrance with an index-based
/// staggered delay derived from [BotanicalMotion].
///
/// The stagger delay is encoded as a `vsync`-aligned [Interval] inside a single
/// [AnimationController] (no async timers), ensuring frame-accurate playback
/// and deterministic `pumpAndSettle()` behavior in widget tests.
///
/// Automatically renders immediately without animation when reduced motion is
/// enabled or [enabled] is `false`.
class StaggeredEntrance extends StatefulWidget {
  const StaggeredEntrance({
    required this.child,
    super.key,
    this.index = 0,
    this.offset = const Offset(0, 14),
    this.duration = BotanicalMotion.slow,
    this.curve = BotanicalMotion.emphasizedDecelerate,
    this.enabled = true,
  });

  final Widget child;
  final int index;
  final Offset offset;
  final Duration duration;
  final Curve curve;
  final bool enabled;

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  CurvedAnimation? _curved;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) {
      return;
    }
    _started = true;

    if (!widget.enabled || BotanicalMotion.reduceMotion(context)) {
      _controller.value = 1.0;
      _setCurvedAnimation(widget.curve);
      return;
    }

    final delay = BotanicalMotion.staggerDelay(context, widget.index);
    final total = delay + widget.duration;
    _controller.duration = total;

    final startFraction = total.inMicroseconds > 0
        ? (delay.inMicroseconds / total.inMicroseconds).clamp(0.0, 0.9)
        : 0.0;
    _setCurvedAnimation(Interval(startFraction, 1.0, curve: widget.curve));
    _controller.forward();
  }

  void _setCurvedAnimation(Curve curve) {
    _curved?.dispose();
    _curved = CurvedAnimation(parent: _controller, curve: curve);
  }

  @override
  void didUpdateWidget(covariant StaggeredEntrance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && _controller.value < 1.0) {
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _curved?.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || BotanicalMotion.reduceMotion(context)) {
      return widget.child;
    }

    final animation = _curved ?? _controller;

    return AnimatedBuilder(
      animation: animation,
      child: widget.child,
      builder: (context, child) {
        final t = animation.value;
        final dx = widget.offset.dx * (1.0 - t);
        final dy = widget.offset.dy * (1.0 - t);
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(offset: Offset(dx, dy), child: child),
        );
      },
    );
  }
}
