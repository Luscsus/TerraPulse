import 'package:material_ui/material_ui.dart';

import '../../../core/theme/botanical_colors.dart';
import '../../../core/theme/botanical_motion.dart';
import '../../../core/theme/botanical_tokens.dart';
import '../../../core/theme/botanical_typography.dart';
import '../../../core/widgets/botanical_pressable.dart';
import '../plant_details_presenter.dart';

/// Compact telemetry metric card for the 2x2 grid on Plant Details.
///
/// Smoothly animates selection borders/halos ([AnimatedContainer]) and
/// interpolates numeric telemetry readouts ([_AnimatedMetricValue]).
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
    final reduceMotion = BotanicalMotion.reduceMotion(context);
    final animDuration = BotanicalMotion.duration(
      context,
      BotanicalMotion.fast,
    );
    final dotColor = switch (status) {
      MetricRangeStatus.optimal => BotanicalColors.primaryContainer,
      MetricRangeStatus.low ||
      MetricRangeStatus.high => BotanicalColors.alertAmber,
      MetricRangeStatus.unknown => BotanicalColors.mutedSlate,
    };

    final card = AnimatedContainer(
      duration: animDuration,
      curve: BotanicalMotion.emphasizedDecelerate,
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
                    AnimatedScale(
                      scale: (selected && !reduceMotion) ? 1.07 : 1.0,
                      duration: animDuration,
                      curve: BotanicalMotion.emphasizedDecelerate,
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: iconBackground,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icon, size: 16, color: iconColor),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Flexible(
                      child: _AnimatedMetricValue(
                        valueText: valueText,
                        style: BotanicalTypography.tabular(
                          textTheme.headlineLarge!.copyWith(
                            fontSize: 24,
                            height: 1.1,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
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
                    AnimatedContainer(
                      duration: animDuration,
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

class _AnimatedMetricValue extends StatelessWidget {
  const _AnimatedMetricValue({required this.valueText, required this.style});

  final String valueText;
  final TextStyle style;

  static _ParsedMetricNumber? _tryParse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final normalized = trimmed.replaceAll(',', '');
    final parsed = double.tryParse(normalized);
    if (parsed == null || !parsed.isFinite) {
      return null;
    }
    final dotIndex = normalized.indexOf('.');
    final decimals = dotIndex >= 0 ? normalized.length - dotIndex - 1 : 0;
    final hasThousandsSeparator = trimmed.contains(',');
    return _ParsedMetricNumber(
      value: parsed,
      decimals: decimals,
      hasThousandsSeparator: hasThousandsSeparator,
    );
  }

  static String _formatAnimated(double value, _ParsedMetricNumber spec) {
    if (spec.decimals > 0) {
      return value.toStringAsFixed(spec.decimals);
    }
    final rounded = value.round();
    if (!spec.hasThousandsSeparator) {
      return rounded.toString();
    }
    final digits = rounded.abs().toString();
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final fromRight = digits.length - i;
      if (i > 0 && fromRight % 3 == 0) {
        buf.write(',');
      }
      buf.write(digits[i]);
    }
    return rounded < 0 ? '-$buf' : buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    final parsed = _tryParse(valueText);
    final duration = BotanicalMotion.duration(context, BotanicalMotion.slow);

    if (parsed == null || duration == Duration.zero) {
      return Text(
        valueText,
        style: style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: parsed.value * 0.85, end: parsed.value),
      duration: duration,
      curve: BotanicalMotion.emphasizedDecelerate,
      builder: (context, animatedValue, _) {
        final isSettled = (animatedValue - parsed.value).abs() < 1e-6;
        final text = isSettled
            ? valueText
            : _formatAnimated(animatedValue, parsed);
        return Text(
          text,
          style: style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }
}

class _ParsedMetricNumber {
  const _ParsedMetricNumber({
    required this.value,
    required this.decimals,
    required this.hasThousandsSeparator,
  });

  final double value;
  final int decimals;
  final bool hasThousandsSeparator;
}
