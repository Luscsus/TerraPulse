import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/botanical_colors.dart';
import '../../../core/theme/botanical_motion.dart';
import '../../../core/theme/botanical_tokens.dart';
import '../../../core/theme/botanical_typography.dart';
import '../../../core/widgets/botanical_card.dart';
import '../../../data/local/plant_profile_box.dart';
import '../../../data/models/history_point.dart';
import '../../../data/models/history_range.dart';
import '../plant_details_presenter.dart';

/// Interactive `24h` / `7d` / `30d` historical telemetry chart card using
/// `fl_chart`, complete with OpenPlantbook optimal target-zone shading.
class PlantHistoryChartCard extends StatelessWidget {
  const PlantHistoryChartCard({
    required this.selectedRange,
    required this.selectedMetric,
    required this.points,
    required this.isLoading,
    required this.onRangeChanged,
    required this.onMetricChanged,
    super.key,
    this.plant,
    this.errorMessage,
    this.onRetry,
  });

  final HistoryRange selectedRange;
  final DetailChartMetric selectedMetric;
  final List<HistoryPoint> points;
  final bool isLoading;
  final PlantProfile? plant;
  final String? errorMessage;
  final ValueChanged<HistoryRange> onRangeChanged;
  final ValueChanged<DetailChartMetric> onMetricChanged;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final optimalRange = optimalRangeForMetric(plant, selectedMetric);

    return BotanicalCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedSwitcher(
                      duration: BotanicalMotion.duration(
                        context,
                        BotanicalMotion.fast,
                      ),
                      switchInCurve: BotanicalMotion.emphasizedDecelerate,
                      switchOutCurve: BotanicalMotion.emphasizedAccelerate,
                      layoutBuilder: (currentChild, previousChildren) => Stack(
                        alignment: Alignment.centerLeft,
                        children: [...previousChildren, ?currentChild],
                      ),
                      child: Text(
                        selectedMetric.chartTitle,
                        key: ValueKey(selectedMetric.chartTitle),
                        style: textTheme.headlineSmall,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Sensor readings vs. optimal range',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _RangeToggle(selected: selectedRange, onChanged: onRangeChanged),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final metric in DetailChartMetric.values) ...[
                  ChoiceChip(
                    key: Key('chart_metric_${metric.name}'),
                    label: Text(metric.shortLabel),
                    selected: selectedMetric == metric,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) {
                      BotanicalMotion.selectionHaptic();
                      onMetricChanged(metric);
                    },
                  ),
                  if (metric != DetailChartMetric.values.last)
                    const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          if (optimalRange != null) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: AnimatedSwitcher(
                duration: BotanicalMotion.duration(
                  context,
                  BotanicalMotion.fast,
                ),
                child: Text(
                  'Target Zone (${_formatRange(optimalRange.$1, optimalRange.$2, selectedMetric)})',
                  key: ValueKey(
                    '${selectedMetric.name}_${optimalRange.$1}_${optimalRange.$2}',
                  ),
                  style: BotanicalTypography.tabular(
                    textTheme.labelSmall!.copyWith(
                      color: BotanicalColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(height: 200, child: _buildChartBody(context, optimalRange)),
        ],
      ),
    );
  }

  Widget _buildChartBody(BuildContext context, (double, double)? optimalRange) {
    if (isLoading) {
      return const _ChartShimmerSkeleton(key: Key('chart_shimmer_skeleton'));
    }

    if (errorMessage != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              color: BotanicalColors.mutedSlate,
              size: 28,
            ),
            const SizedBox(height: 8),
            Text(
              errorMessage!,
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 10),
              OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ],
        ),
      );
    }

    final validPoints = <({int index, HistoryPoint point, double value})>[];
    for (var i = 0; i < points.length; i++) {
      final v = extractHistoryValue(points[i], selectedMetric);
      if (v != null) {
        validPoints.add((index: i, point: points[i], value: v));
      }
    }

    if (validPoints.isEmpty) {
      return Center(
        child: Text(
          'No ${selectedRange.apiValue} readings recorded yet.',
          style: Theme.of(context).textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ),
      );
    }

    final spots = [
      for (var i = 0; i < validPoints.length; i++)
        FlSpot(i.toDouble(), validPoints[i].value),
    ];

    final bounds = _computeYBounds(validPoints, optimalRange);
    final labelStep = math.max(1, (validPoints.length / 4).ceil());

    return LineChart(
      duration: BotanicalMotion.duration(context, BotanicalMotion.medium),
      curve: BotanicalMotion.emphasizedDecelerate,
      LineChartData(
        minX: 0,
        maxX: math.max(1, validPoints.length - 1).toDouble(),
        minY: bounds.minY,
        maxY: bounds.maxY,
        clipData: const FlClipData.all(),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: bounds.interval,
          getDrawingHorizontalLine: (value) => FlLine(
            color: BotanicalColors.botanicalBorder.withValues(alpha: 0.6),
            strokeWidth: 1,
            dashArray: const [4, 4],
          ),
        ),
        borderData: FlBorderData(show: false),
        rangeAnnotations: RangeAnnotations(
          horizontalRangeAnnotations: [
            if (optimalRange != null)
              HorizontalRangeAnnotation(
                y1: optimalRange.$1,
                y2: optimalRange.$2,
                color: BotanicalColors.mintHighlight.withValues(alpha: 0.65),
              ),
          ],
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              interval: bounds.interval,
              getTitlesWidget: (value, meta) {
                if (value == meta.min || value == meta.max) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    _formatAxisY(value, selectedMetric),
                    style: BotanicalTypography.tabular(
                      Theme.of(context).textTheme.bodySmall!
                          .copyWith(fontSize: 10.5),
                    ),
                    textAlign: TextAlign.right,
                  ),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              interval: 1,
              getTitlesWidget: (value, meta) {
                final idx = value.round();
                if (idx < 0 || idx >= validPoints.length) {
                  return const SizedBox.shrink();
                }
                final isLast = idx == validPoints.length - 1;
                final show = idx == 0 || isLast || idx % labelStep == 0;
                if (!show) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _formatBucketLabel(
                      validPoints[idx].point.bucket.toLocal(),
                      selectedRange,
                    ),
                    style: BotanicalTypography.tabular(
                      Theme.of(context).textTheme.bodySmall!.copyWith(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          handleBuiltInTouches: true,
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => BotanicalColors.inverseSurface,
            tooltipBorderRadius: BotanicalTokens.borderRadiusDefault,
            getTooltipItems: (touchedSpots) {
              return touchedSpots.map((spot) {
                final idx = spot.x.round().clamp(0, validPoints.length - 1);
                final bucket = validPoints[idx].point.bucket.toLocal();
                final valueLabel = formatMetricValue(spot.y, selectedMetric);
                final timeLabel = _formatTooltipTime(bucket, selectedRange);
                return LineTooltipItem(
                  '$valueLabel\n',
                  BotanicalTypography.tabular(
                    Theme.of(context).textTheme.labelMedium!
                        .copyWith(color: BotanicalColors.inverseOnSurface),
                  ),
                  children: [
                    TextSpan(
                      text: timeLabel,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: BotanicalColors.inversePrimary,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                );
              }).toList();
            },
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: validPoints.length > 2,
            preventCurveOverShooting: true,
            color: BotanicalColors.primaryContainer,
            barWidth: 3,
            isStrokeCapRound: true,
            dotData: FlDotData(
              show: validPoints.length <= 10,
              getDotPainter: (spot, percent, barData, index) =>
                  FlDotCirclePainter(
                    radius: 3.5,
                    color: BotanicalColors.surfaceContainerLowest,
                    strokeWidth: 2.2,
                    strokeColor: BotanicalColors.primaryContainer,
                  ),
            ),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  BotanicalColors.primaryContainer.withValues(alpha: 0.22),
                  BotanicalColors.primaryContainer.withValues(alpha: 0.02),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  ({double minY, double maxY, double interval}) _computeYBounds(
    List<({int index, HistoryPoint point, double value})> validPoints,
    (double, double)? optimalRange,
  ) {
    var minVal = validPoints.first.value;
    var maxVal = validPoints.first.value;
    for (final entry in validPoints) {
      if (entry.value < minVal) minVal = entry.value;
      if (entry.value > maxVal) maxVal = entry.value;
    }

    if (optimalRange != null &&
        selectedMetric != DetailChartMetric.illuminance) {
      minVal = math.min(minVal, optimalRange.$1);
      maxVal = math.max(maxVal, optimalRange.$2);
    }

    final span = math.max(1.0, maxVal - minVal);
    final padding = span * 0.18;
    var minY = minVal - padding;
    var maxY = maxVal + padding;

    if (selectedMetric == DetailChartMetric.soilMoisture ||
        selectedMetric == DetailChartMetric.airHumidity) {
      minY = minY.clamp(0.0, 95.0);
      maxY = maxY.clamp(minY + 10, 100.0);
    } else if (selectedMetric == DetailChartMetric.illuminance) {
      minY = math.max(0.0, minY);
    }

    final interval = math.max(1.0, (maxY - minY) / 4);
    return (minY: minY, maxY: maxY, interval: interval);
  }

  static String _formatAxisY(double value, DetailChartMetric metric) {
    if (metric == DetailChartMetric.illuminance && value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}k';
    }
    return value.round().toString();
  }

  static String _formatRange(
    double low,
    double high,
    DetailChartMetric metric,
  ) {
    if (metric == DetailChartMetric.illuminance) {
      return '${formatLuxValue(low)}–${formatLuxValue(high)} lx';
    }
    final unit = metric.unit == '%' ? '%' : metric.unit;
    return '${low.round()}–${high.round()}$unit';
  }

  static String _formatBucketLabel(DateTime dt, HistoryRange range) {
    if (range == HistoryRange.hours24) {
      final hh = dt.hour.toString().padLeft(2, '0');
      return '$hh:00';
    }
    return '${dt.day}.${dt.month}.';
  }

  static String _formatTooltipTime(DateTime dt, HistoryRange range) {
    final date = '${dt.day}.${dt.month}.';
    if (range == HistoryRange.days30) {
      return date;
    }
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$date $hh:$mm';
  }
}

class _RangeToggle extends StatelessWidget {
  const _RangeToggle({required this.selected, required this.onChanged});

  final HistoryRange selected;
  final ValueChanged<HistoryRange> onChanged;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: BotanicalColors.surfaceContainerLow,
        borderRadius: BotanicalTokens.borderRadiusDefault,
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final range in HistoryRange.values)
              GestureDetector(
                key: Key('history_range_${range.apiValue}'),
                onTap: () {
                  BotanicalMotion.selectionHaptic();
                  onChanged(range);
                },
                child: AnimatedContainer(
                  duration: BotanicalMotion.duration(
                    context,
                    BotanicalMotion.fast,
                  ),
                  curve: BotanicalMotion.emphasizedDecelerate,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: selected == range
                        ? BotanicalColors.primary
                        : Colors.transparent,
                    borderRadius: BotanicalTokens.borderRadiusSm,
                  ),
                  child: Text(
                    range.apiValue,
                    style: BotanicalTypography.tabular(
                      Theme.of(context).textTheme.labelMedium!.copyWith(
                        fontSize: 11.5,
                        color: selected == range
                            ? BotanicalColors.onPrimary
                            : BotanicalColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ChartShimmerSkeleton extends StatefulWidget {
  const _ChartShimmerSkeleton({super.key});

  @override
  State<_ChartShimmerSkeleton> createState() => _ChartShimmerSkeletonState();
}

class _ChartShimmerSkeletonState extends State<_ChartShimmerSkeleton>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  bool _isLooping = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shouldLoop = BotanicalMotion.shouldRunAmbientLoop(context);
    if (shouldLoop == _isLooping) {
      return;
    }
    _isLooping = shouldLoop;
    if (shouldLoop) {
      _controller ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1400),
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
    final controller = _controller;
    if (controller == null) {
      return CustomPaint(
        size: const Size(double.infinity, 200),
        painter: const _ChartShimmerPainter(shimmerPosition: 0.35),
      );
    }

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return CustomPaint(
          size: const Size(double.infinity, 200),
          painter: _ChartShimmerPainter(shimmerPosition: controller.value),
        );
      },
    );
  }
}

class _ChartShimmerPainter extends CustomPainter {
  const _ChartShimmerPainter({required this.shimmerPosition});

  final double shimmerPosition;

  @override
  void paint(Canvas canvas, Size size) {
    final chartRect = Rect.fromLTWH(38, 10, size.width - 46, size.height - 38);

    // Subtle botanical target-zone wash
    final targetRect = Rect.fromLTWH(
      chartRect.left,
      chartRect.top + chartRect.height * 0.25,
      chartRect.width,
      chartRect.height * 0.42,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(targetRect, const Radius.circular(8)),
      Paint()..color = BotanicalColors.mintHighlight.withValues(alpha: 0.4),
    );

    // Horizontal guide bars + Y-axis label stubs
    final linePaint = Paint()
      ..color = BotanicalColors.botanicalBorder.withValues(alpha: 0.55)
      ..strokeWidth = 1;
    final stubPaint = Paint()
      ..color = BotanicalColors.surfaceContainerHigh.withValues(alpha: 0.8);

    for (var i = 0; i < 4; i++) {
      final y = chartRect.top + (chartRect.height / 3) * i;
      canvas.drawLine(
        Offset(chartRect.left, y),
        Offset(chartRect.right, y),
        linePaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(4, y - 4, 24, 8),
          const Radius.circular(4),
        ),
        stubPaint,
      );
    }

    // Bottom X-axis label stubs
    for (var i = 0; i < 4; i++) {
      final x = chartRect.left + (chartRect.width - 34) * (i / 3);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, size.height - 16, 34, 8),
          const Radius.circular(4),
        ),
        stubPaint,
      );
    }

    // Soft wave curve placeholder with moving shimmer gradient
    final sweepCenter = -0.3 + shimmerPosition * 1.6;
    final shimmerShader = LinearGradient(
      begin: Alignment(sweepCenter - 0.45, 0),
      end: Alignment(sweepCenter + 0.45, 0),
      colors: [
        BotanicalColors.surfaceContainerHigh.withValues(alpha: 0.55),
        BotanicalColors.secondaryContainer.withValues(alpha: 0.85),
        BotanicalColors.surfaceContainerHigh.withValues(alpha: 0.55),
      ],
    ).createShader(chartRect);

    final wavePath = Path()
      ..moveTo(chartRect.left, chartRect.top + chartRect.height * 0.62)
      ..cubicTo(
        chartRect.left + chartRect.width * 0.25,
        chartRect.top + chartRect.height * 0.30,
        chartRect.left + chartRect.width * 0.50,
        chartRect.top + chartRect.height * 0.72,
        chartRect.left + chartRect.width * 0.75,
        chartRect.top + chartRect.height * 0.38,
      )
      ..quadraticBezierTo(
        chartRect.left + chartRect.width * 0.90,
        chartRect.top + chartRect.height * 0.24,
        chartRect.right,
        chartRect.top + chartRect.height * 0.42,
      );

    canvas.drawPath(
      wavePath,
      Paint()
        ..shader = shimmerShader
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ChartShimmerPainter oldDelegate) =>
      oldDelegate.shimmerPosition != shimmerPosition;
}
