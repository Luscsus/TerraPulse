import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:terrapulse_app/core/navigation/app_routes.dart';
import 'package:terrapulse_app/core/theme/botanical_theme.dart';
import 'package:terrapulse_app/core/widgets/staggered_entrance.dart';
import 'package:terrapulse_app/data/local/cached_plant_state_box.dart';
import 'package:terrapulse_app/data/repositories/telemetry_repository.dart';
import 'package:terrapulse_app/features/plants/my_plants_screen.dart';
import 'package:terrapulse_app/features/plants/plant_details_screen.dart';
import 'package:terrapulse_app/features/plants/plant_status_presenter.dart';
import 'package:terrapulse_app/features/plants/widgets/plant_list_card.dart';

CachedPlantState _state({
  required String id,
  required double moisture,
  required int health,
  String plantState = 'ok',
  double battery = 92,
}) {
  return CachedPlantState(
    plantEntityId: id,
    lastUpdated: DateTime(2026, 12, 10, 12, 0),
    plantState: plantState,
    soilMoisture: moisture,
    temperature: 22.5,
    airHumidity: 56,
    illuminance: 1450,
    dli: 6.4,
    vpd: 1.0,
    battery: battery,
    healthScorePercent: health,
  );
}

Widget _wrapWithRouter(Widget home) {
  final router = GoRouter(
    initialLocation: AppRoutes.plants,
    routes: [
      GoRoute(path: AppRoutes.plants, builder: (context, state) => home),
      GoRoute(
        path: AppRoutes.plantDetails,
        builder: (context, state) =>
            PlantDetailsScreen(plantEntityId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: AppRoutes.addPlant,
        builder: (context, state) =>
            const Scaffold(body: Text('Wizard Screen')),
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (context, state) =>
            const Scaffold(body: Text('Settings Screen')),
      ),
    ],
  );
  return MaterialApp.router(theme: BotanicalTheme.light, routerConfig: router);
}

void main() {
  group('plant_status_presenter', () {
    final demo = demoPlantProfiles();

    test('classifies healthy, thirsty, low battery, and missing data', () {
      final healthy = evaluatePlantStatus(
        demo[0],
        _state(id: 'usr_9f8a_s01', moisture: 45, health: 98),
      );
      expect(healthy.severity, PlantCareSeverity.healthy);
      expect(healthy.badgeLabel, '98% Healthy');
      expect(healthy.isLowBattery, isFalse);

      final thirsty = evaluatePlantStatus(
        demo[2],
        _state(
          id: 'usr_9f8a_s03',
          moisture: 18,
          health: 62,
          plantState: 'problem',
          battery: 14,
        ),
      );
      expect(thirsty.severity, PlantCareSeverity.needsWater);
      expect(thirsty.badgeLabel, 'Needs Water • 18%');
      expect(thirsty.isLowBattery, isTrue);

      final missing = evaluatePlantStatus(demo[1], null);
      expect(missing.severity, PlantCareSeverity.noData);
      expect(missing.badgeLabel, 'Awaiting Sensor');
    });

    test('builds Botanical Diagnostic summary', () {
      final states = {
        'usr_9f8a_s01': _state(id: 'usr_9f8a_s01', moisture: 45, health: 98),
        'usr_9f8a_s02': _state(id: 'usr_9f8a_s02', moisture: 42, health: 94),
        'usr_9f8a_s03': _state(
          id: 'usr_9f8a_s03',
          moisture: 18,
          health: 65,
          plantState: 'problem',
        ),
      };
      expect(
        buildDiagnosticSummary(demo, states),
        '2 thriving in optimum moisture, 1 thirsty pal.',
      );
    });

    test('formats species names cleanly', () {
      expect(formatSpeciesName('monstera deliciosa'), 'Monstera deliciosa');
      expect(formatSpeciesName('ficus_lyrata'), 'Ficus lyrata');
    });
  });

  group('MyPlantsScreen', () {
    final demo = demoPlantProfiles();
    final states = [
      _state(id: 'usr_9f8a_s01', moisture: 45, health: 98),
      _state(id: 'usr_9f8a_s02', moisture: 42, health: 94),
      _state(
        id: 'usr_9f8a_s03',
        moisture: 18,
        health: 62,
        plantState: 'problem',
        battery: 14,
      ),
    ];

    testWidgets('renders cards, diagnostic summary, and navigates on tap', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _wrapWithRouter(
          MyPlantsScreen(initialPlants: demo, initialStates: states),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('My Plants'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(
        find.text('2 thriving in optimum moisture, 1 thirsty pal.'),
        findsOneWidget,
      );

      expect(find.text('Living Room Monstera'), findsOneWidget);
      expect(find.text('Monstera deliciosa'), findsOneWidget);
      expect(find.text('98% Healthy'), findsOneWidget);

      expect(find.text('Study Ficus'), findsOneWidget);
      expect(find.text('Needs Water • 18%'), findsOneWidget);
      expect(find.text('14% Bat'), findsOneWidget);

      await tester.tap(find.byKey(const Key('plant_card_usr_9f8a_s01')));
      await tester.pumpAndSettle();

      expect(find.text('Plant Details'), findsOneWidget);
      expect(find.text('usr_9f8a_s01'), findsOneWidget);
    });

    testWidgets('filters by search query and Needs Care chip', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _wrapWithRouter(
          MyPlantsScreen(initialPlants: demo, initialStates: states),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('my_plants_search_toggle')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('my_plants_search_field')),
        'Ficus',
      );
      await tester.pumpAndSettle();

      expect(find.text('Study Ficus'), findsOneWidget);
      expect(find.text('Living Room Monstera'), findsNothing);

      // Clear search and test filter chips
      await tester.tap(find.byKey(const Key('my_plants_search_toggle')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('my_plants_filter_toggle')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('filter_chip_needs_care')));
      await tester.pumpAndSettle();

      expect(find.text('Study Ficus'), findsOneWidget);
      expect(find.text('Living Room Monstera'), findsNothing);
    });

    testWidgets('empty state loads demo plants and sync shows offline state', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _wrapWithRouter(
          MyPlantsScreen(
            initialPlants: const [],
            onRefreshOverride: (ids) async =>
                PlantStatesResult(states: states, isFromCache: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No plants added yet'), findsOneWidget);

      await tester.tap(find.byKey(const Key('my_plants_load_demo_button')));
      await tester.pumpAndSettle();

      expect(find.text('Living Room Monstera'), findsOneWidget);
      expect(find.text('Offline'), findsOneWidget);
    });

    testWidgets(
      'uses staggered entrances and shared Hero avatar tags into PlantDetailsScreen',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrapWithRouter(
            MyPlantsScreen(initialPlants: demo, initialStates: states),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(StaggeredEntrance), findsNWidgets(3));
        expect(
          find.byKey(const Key('my_plants_search_section')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('my_plants_filter_section')),
          findsOneWidget,
        );

        final expectedTag = PlantListCard.avatarHeroTag('usr_9f8a_s01');
        expect(
          tester.widgetList<Hero>(find.byType(Hero)).map((h) => h.tag),
          contains(expectedTag),
        );

        await tester.tap(find.byKey(const Key('plant_card_usr_9f8a_s01')));
        await tester.pumpAndSettle();

        expect(find.text('Plant Details'), findsOneWidget);
        expect(
          tester.widgetList<Hero>(find.byType(Hero)).map((h) => h.tag),
          contains(expectedTag),
        );
      },
    );
  });
}
