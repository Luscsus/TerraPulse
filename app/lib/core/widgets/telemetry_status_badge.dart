import 'package:material_ui/material_ui.dart';

import '../theme/botanical_colors.dart';
import '../theme/botanical_motion.dart';
import '../theme/botanical_tokens.dart';
import '../theme/botanical_typography.dart';

/// Semantic state for [TelemetryStatusBadge].
enum TelemetryBadgeTone { online, healthy, warning, error, offline }

/// Pill-shaped telemetry or health status badge matching `DESIGN.md`.
///
/// When [showDot] is enabled for [TelemetryBadgeTone.online], renders a subtle
/// pulsing live-telemetry beacon (respecting reduced-motion preferences and
/// [pulseDot]).
class TelemetryStatusBadge extends StatelessWidget {
  const TelemetryStatusBadge({
    required this.label,
    required this.tone,
    super.key,
    this.icon,
    this.showDot = false,
    this.pulseDot,
  });

  final String label;
  final TelemetryBadgeTone tone;
  final IconData? icon;
  final bool showDot;

  /// Explicitly enables or disables the pulsing halo around the status dot.
  ///
  /// When omitted, automatically pulses for [TelemetryBadgeTone.online] whenever
  /// [BotanicalMotion.shouldRunAmbientLoop] permits ambient motion.
  final bool? pulseDot;

  @override
  Widget build(BuildContext context) {
    final style = _resolveTone(tone);
    final shouldPulse =
        showDot &&
        tone == TelemetryBadgeTone.online &&
        !BotanicalMotion.reduceMotion(context) &&
        (pulseDot ?? BotanicalMotion.shouldRunAmbientLoop(context));

    return DecoratedBox(
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BotanicalTokens.borderRadiusPill,
        border: style.border != null ? Border.all(color: style.border!) : null,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showDot) ...[
              _LiveBeaconDot(color: style.dotColor, pulse: shouldPulse),
              const SizedBox(width: 6),
            ] else if (icon != null) ...[
              Icon(icon, size: 14, color: style.foreground),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: BotanicalTypography.tabular(
                Theme.of(context).textTheme.labelMedium!.copyWith(
                  color: style.foreground,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  _BadgeStyle _resolveTone(TelemetryBadgeTone tone) {
    return switch (tone) {
      TelemetryBadgeTone.online => _BadgeStyle(
        background: BotanicalColors.mintHighlight,
        foreground: BotanicalColors.deepForest,
        border: BotanicalColors.primaryContainer.withValues(alpha: 0.2),
        dotColor: BotanicalColors.primaryContainer,
      ),
      TelemetryBadgeTone.healthy => const _BadgeStyle(
        background: BotanicalColors.secondaryContainer,
        foreground: BotanicalColors.onPrimaryFixedVariant,
        dotColor: BotanicalColors.primary,
      ),
      TelemetryBadgeTone.warning => _BadgeStyle(
        background: BotanicalColors.alertAmberSurface,
        foreground: BotanicalColors.tertiary,
        border: BotanicalColors.alertAmber.withValues(alpha: 0.3),
        dotColor: BotanicalColors.alertAmber,
      ),
      TelemetryBadgeTone.error => const _BadgeStyle(
        background: BotanicalColors.errorContainer,
        foreground: BotanicalColors.onErrorContainer,
        dotColor: BotanicalColors.error,
      ),
      TelemetryBadgeTone.offline => const _BadgeStyle(
        background: BotanicalColors.offlineBadgeSurface,
        foreground: BotanicalColors.mutedSlate,
        border: BotanicalColors.offlineBadgeBorder,
        dotColor: BotanicalColors.mutedSlate,
      ),
    };
  }
}

class _BadgeStyle {
  const _BadgeStyle({
    required this.background,
    required this.foreground,
    required this.dotColor,
    this.border,
  });

  final Color background;
  final Color foreground;
  final Color dotColor;
  final Color? border;
}

class _LiveBeaconDot extends StatefulWidget {
  const _LiveBeaconDot({required this.color, required this.pulse});

  final Color color;
  final bool pulse;

  @override
  State<_LiveBeaconDot> createState() => _LiveBeaconDotState();
}

class _LiveBeaconDotState extends State<_LiveBeaconDot>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    _syncController();
  }

  @override
  void didUpdateWidget(covariant _LiveBeaconDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pulse != widget.pulse) {
      _syncController();
    }
  }

  void _syncController() {
    if (widget.pulse) {
      _controller ??= AnimationController(
        vsync: this,
        duration: BotanicalMotion.pulse,
      )..repeat();
    } else {
      _controller?.dispose();
      _controller = null;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final coreDot = Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
    );

    final controller = _controller;
    if (controller == null) {
      return SizedBox(width: 10, height: 10, child: Center(child: coreDot));
    }

    return SizedBox(
      key: const Key('telemetry_beacon_pulse'),
      width: 10,
      height: 10,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, child) {
          final progress = BotanicalMotion.emphasizedDecelerate.transform(
            controller.value,
          );
          final ringScale = 0.8 + progress * 1.1;
          final ringOpacity = (1.0 - progress) * 0.55;
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Transform.scale(
                scale: ringScale,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.color.withValues(alpha: ringOpacity),
                  ),
                ),
              ),
              child!,
            ],
          );
        },
        child: coreDot,
      ),
    );
  }
}
