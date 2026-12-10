import 'package:material_ui/material_ui.dart';

import '../theme/botanical_colors.dart';
import '../theme/botanical_tokens.dart';
import '../theme/botanical_typography.dart';

/// Semantic state for [TelemetryStatusBadge].
enum TelemetryBadgeTone { online, healthy, warning, error, offline }

/// Pill-shaped telemetry or health status badge matching `DESIGN.md`.
class TelemetryStatusBadge extends StatelessWidget {
  const TelemetryStatusBadge({
    required this.label,
    required this.tone,
    super.key,
    this.icon,
    this.showDot = false,
  });

  final String label;
  final TelemetryBadgeTone tone;
  final IconData? icon;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    final style = _resolveTone(tone);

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
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: style.dotColor,
                  shape: BoxShape.circle,
                ),
              ),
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
