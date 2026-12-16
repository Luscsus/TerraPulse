import 'package:material_ui/material_ui.dart';

import '../../../core/theme/botanical_colors.dart';
import '../../../core/theme/botanical_tokens.dart';
import '../../../core/theme/botanical_typography.dart';
import '../../../core/widgets/botanical_pressable.dart';
import '../plant_details_presenter.dart';

/// Compact telemetry metric card for the 2x2 grid on Plant Details.
class TelemetryMetricCard extends StatelessWidget {
  const TelemetryMetricCard({
    required this.label,
    required this.valueText,
    required this.unitText,
    required this.optimalText,
    required this.icon,
    required this.iconBackground,
    required this.iconColor,
    required this.status,
    super.key,
    this.selected = false,
    this.onTap,
  });

  final String label;
  final String valueText;
  final String unitText;
  final String optimalText;
  final IconData icon;
  final Color iconBackground;
  final Color iconColor;
  final MetricRangeStatus status;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final dotColor = switch (status) {
      MetricRangeStatus.optimal => BotanicalColors.primaryContainer,
      MetricRangeStatus.low ||
      MetricRangeStatus.high => BotanicalColors.alertAmber,
      MetricRangeStatus.unknown => BotanicalColors.mutedSlate,
    };

    final card = DecoratedBox(
      decoration: BoxDecoration(
        color: BotanicalColors.surfaceContainerLowest,
        borderRadius: BotanicalTokens.borderRadiusLg,
        border: Border.all(
          color: selected
              ? BotanicalColors.primaryContainer
              : BotanicalColors.botanicalBorder,
          width: selected ? 1.75 : 1,
        ),
        boxShadow: selected
            ? BotanicalTokens.primaryHaloShadow
            : BotanicalTokens.baseCardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BotanicalTokens.borderRadiusLg,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          splashColor: BotanicalColors.mintHighlight,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: textTheme.bodySmall?.copyWith(
                          color: BotanicalColors.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                          fontSize: 12.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: iconBackground,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, size: 16, color: iconColor),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Flexible(
                      child: Text(
                        valueText,
                        style: BotanicalTypography.tabular(
                          textTheme.headlineLarge!.copyWith(
                            fontSize: 24,
                            height: 1.1,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (unitText.isNotEmpty) ...[
                      const SizedBox(width: 3),
                      Text(
                        unitText,
                        style: textTheme.bodyMedium?.copyWith(
                          color: BotanicalColors.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        optimalText,
                        style: BotanicalTypography.tabular(
                          textTheme.bodySmall!.copyWith(
                            fontSize: 11.5,
                            color:
                                status == MetricRangeStatus.low ||
                                    status == MetricRangeStatus.high
                                ? BotanicalColors.tertiary
                                : BotanicalColors.onSurfaceVariant,
                          ),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return BotanicalPressable(enabled: onTap != null, child: card);
  }
}
