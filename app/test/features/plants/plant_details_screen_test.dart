import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:terrapulse_app/core/theme/botanical_motion.dart';
import 'package:terrapulse_app/core/theme/botanical_theme.dart';
import 'package:terrapulse_app/data/local/cached_plant_state_box.dart';
import 'package:terrapulse_app/data/models/history_point.dart';
import 'package:terrapulse_app/data/models/history_range.dart';
import 'package:terrapulse_app/data/models/streak_summary.dart';
import 'package:terrapulse_app/features/plants/plant_details_presenter.dart';
import 'package:terrapulse_app/features/plants/plant_details_screen.dart';
import 'package:terrapulse_app/features/plants/plant_status_presenter.dart';
import 'package:terrapulse_app/features/plants/widgets/plant_history_chart_card.dart';

List<HistoryPoint> _sampleHistory(int count) {
  final start = DateTime.utc(2026, 12, 9, 12);
  return List.generate(count, (i) {
    return HistoryPoint(
      bucket: start.add(Duration(hours: i)),
      plantEntityId: 'usr_9f8a_s01',
      species: 'monstera deliciosa',
      avgSoilMoisture: 48.0 + (i % 6),
      avgTemperature: 22.0 + (i % 3) * 0.4,
      avgAirHumidity: 55.0 + (i % 4),
      avgIlluminance: 800.0 + i * 50,
      dli: 6.4,
      avgVpd: 0.95,
      battery: 94.0,
      totalSamples: 1,
      okSamples: 1,
    );
  });
}

void main() {
  group('plant_details_presenter', () {
    test('evaluates metric ranges accurately', () {
      expect(evaluateMetricRange(45, 25, 65), MetricRangeStatus.optimal);
      expect(evaluateMetricRange(18, 25, 65), MetricRangeStatus.low);
      expect(evaluateMetricRange(72, 25, 65), MetricRangeStatus.high);
      expect(evaluateMetricRange(null, 25, 65), MetricRangeStatus.unknown);
      expect(evaluateMetricRange(45, 0, 0), MetricRangeStatus.unknown);
    });

    test('formats lux values and relative timestamps', () {
      expect(formatLuxValue(850), '850');
      expect(formatLuxValue(1450), '1,450');
      expect(formatLuxValue(12500), '12,500');

      final now = DateTime(2026, 12, 10, 14, 0);
      expect(formatRelativeAge(null, now: now), 'Not synced');
      expect(
        formatRelativeAge(now.subtract(const Duration(seconds: 20)), now: now),
        'Just now',
      );
      expect(
        formatRelativeAge(now.subtract(const Duration(minutes: 5)), now: now),
        '5m ago',
      );
      expect(
        formatRelativeAge(now.subtract(const Duration(hours: 3)), now: now),
        '3h ago',
      );
      expect(
        formatRelativeAge(now.subtract(const Duration(days: 2)), now: now),
        '2d ago',
      );
    });

    test('builds actionable root condition insights', () {
      final plant = demoPlantProfiles().first;
      final healthyState = CachedPlantState(
        plantEntityId: plant.plantEntityId,
        lastUpdated: DateTime(2026, 12, 10, 12),
        plantState: 'ok',
        soilMoisture: 54,
        temperature: 22.8,
        airHumidity: 58,
        illuminance: 1450,
        dli: 6.4,
        vpd: 0.92,
        battery: 94,
        healthScorePercent: 98,
      );

      final thriving = buildConditionInsight(
        plant: plant,
        state: healthyState,
        streaks: const StreakSummary(
          plantEntityId: 'usr_9f8a_s01',
          currentStreak: 14,
          longestStreak: 14,
          healthScorePercent: 98,
          healthStatus: 'optimal',
          healthyDays: 14,
          totalDaysEvaluated: 14,
        ),
      );
      expect(thriving.isWarning, isFalse);
      expect(thriving.title, 'Thriving Root Conditions');
      expect(thriving.body, contains('14-day healthy streak'));

      final dry = buildConditionInsight(
        plant: plant,
        state: healthyState.copyWith(soilMoisture: 18),
        streaks: null,
      );
      expect(dry.isWarning, isTrue);
      expect(dry.title, 'Watering Recommended');
    });
  });

  group('PlantDetailsScreen', () {
    final plant = demoPlantProfiles().first;
    final state = CachedPlantState(
      plantEntityId: plant.plantEntityId,
      lastUpdated: DateTime.now().subtract(const Duration(minutes: 2)),
      plantState: 'ok',
      soilMoisture: 54,
      temperature: 22.8,
      airHumidity: 58,
      illuminance: 1450,
      dli: 6.4,
      vpd: 0.92,
      battery: 94,
      healthScorePercent: 98,
    );
    const streaks = StreakSummary(
      plantEntityId: 'usr_9f8a_s01',
      species: 'monstera deliciosa',
      currentStreak: 14,
      longestStreak: 21,
      healthScorePercent: 98,
      healthStatus: 'optimal',
      healthyDays: 14,
      totalDaysEvaluated: 14,
    );

    testWidgets(
      'renders metrics, thresholds, chart, and switches range/metric',
      (WidgetTester tester) async {
        final loadedRanges = <HistoryRange>[];

        await tester.pumpWidget(
          MaterialApp(
            theme: BotanicalTheme.light,
            home: PlantDetailsScreen(
              plantEntityId: plant.plantEntityId,
              initialPlant: plant,
              initialState: state,
              initialHistory: _sampleHistory(8),
              initialStreaks: streaks,
              onLoadHistoryOverride: (range) async {
                loadedRanges.add(range);
                return _sampleHistory(range == HistoryRange.days30 ? 10 : 6);
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Living Room Monstera'), findsOneWidget);
        expect(find.text('Monstera deliciosa'), findsOneWidget);
        expect(find.text('94%'), findsOneWidget);
        expect(find.text('98% Healthy'), findsOneWidget);
        expect(find.text('14-day streak'), findsOneWidget);
        expect(find.text('SOILSENS-V5W'), findsOneWidget);

        expect(
          find.descendant(
            of: find.byKey(const Key('metric_card_moisture')),
            matching: find.text('54'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('metric_card_temperature')),
            matching: find.text('22.8'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('metric_card_humidity')),
            matching: find.text('58'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('metric_card_light')),
            matching: find.text('1,450'),
          ),
          findsOneWidget,
        );
        expect(find.text('Optimal: 25–65%'), findsOneWidget);

        // Scroll down until the chart metric chips and LineChart are fully visible
        final tempChip = find.byKey(const Key('chart_metric_temperature'));
        await tester.scrollUntilVisible(
          tempChip,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        final range7d = find.byKey(const Key('history_range_7d'));
        await tester.ensureVisible(range7d);
        await tester.pumpAndSettle();

        expect(find.byType(LineChart), findsOneWidget);
        expect(find.text('Moisture Trends'), findsOneWidget);
        expect(find.text('Target Zone (25–65%)'), findsOneWidget);

        await tester.tap(range7d);
        await tester.pumpAndSettle();
        expect(loadedRanges, contains(HistoryRange.days7));

        await tester.tap(find.byKey(const Key('history_range_30d')));
        await tester.pumpAndSettle();
        expect(loadedRanges, contains(HistoryRange.days30));

        await tester.ensureVisible(tempChip);
        await tester.pumpAndSettle();
        await tester.tap(tempChip);
        await tester.pumpAndSettle();
        expect(find.text('Temperature Trends'), findsOneWidget);
        expect(find.text('Target Zone (16–30°C)'), findsOneWidget);
      },
    );

    testWidgets('opens OpenPlantbook thresholds bottom sheet', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: BotanicalTheme.light,
          home: PlantDetailsScreen(
            plantEntityId: plant.plantEntityId,
            initialPlant: plant,
            initialState: state,
            initialHistory: _sampleHistory(6),
            initialStreaks: streaks,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final button = find.byKey(const Key('plant_details_thresholds_button'));
      await tester.scrollUntilVisible(
        button,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(find.text('Optimal OpenPlantbook Thresholds'), findsOneWidget);
      expect(find.text('Vapour Pressure Deficit (VPD)'), findsOneWidget);
    });

    testWidgets(
      'shows botanical shimmer skeleton while loading and animates LineChart transitions',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: BotanicalTheme.light,
            home: Scaffold(
              body: PlantHistoryChartCard(
                selectedRange: HistoryRange.hours24,
                selectedMetric: DetailChartMetric.soilMoisture,
                points: const [],
                isLoading: true,
                plant: plant,
                onRangeChanged: (_) {},
                onMetricChanged: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('chart_shimmer_skeleton')), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsNothing);

        await tester.pumpWidget(
          MaterialApp(
            theme: BotanicalTheme.light,
            home: Scaffold(
              body: PlantHistoryChartCard(
                selectedRange: HistoryRange.hours24,
                selectedMetric: DetailChartMetric.soilMoisture,
                points: _sampleHistory(6),
                isLoading: false,
                plant: plant,
                onRangeChanged: (_) {},
                onMetricChanged: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final lineChart = tester.widget<LineChart>(find.byType(LineChart));
        expect(lineChart.duration, BotanicalMotion.medium);
        expect(lineChart.curve, BotanicalMotion.emphasizedDecelerate);
      },
    );

    testWidgets('tracks per-plant misting care (#32) and opens delete dialog (#31)', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: BotanicalTheme.light,
          home: PlantDetailsScreen(
            plantEntityId: plant.plantEntityId,
            initialPlant: plant,
            initialState: state,
            initialHistory: _sampleHistory(6),
            initialStreaks: streaks,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Per-plant Mist Care Tracking (#32)
      final mistButton = find.byKey(const Key('plant_details_mist_button'));
      await tester.scrollUntilVisible(
        mistButton,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(mistButton);
      await tester.pumpAndSettle();
      expect(find.textContaining('0 mists logged'), findsOneWidget);

      await tester.tap(mistButton);
      await tester.pumpAndSettle();
      expect(find.textContaining('1 mist logged'), findsOneWidget);

      // Delete plant action in AppBar (#31)
      await tester.tap(find.byKey(const Key('plant_details_delete_button')));
      await tester.pumpAndSettle();
      expect(find.text('Delete "${plant.customName}"?'), findsOneWidget);
      expect(
        find.byKey(const Key('plant_details_confirm_delete_button')),
        findsOneWidget,
      );
    });
  });
}
