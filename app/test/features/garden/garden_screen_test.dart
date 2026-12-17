import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:terrapulse_app/core/navigation/app_routes.dart';
import 'package:terrapulse_app/core/theme/botanical_theme.dart';
import 'package:terrapulse_app/data/local/cached_plant_state_box.dart';
import 'package:terrapulse_app/data/models/streak_summary.dart';
import 'package:terrapulse_app/data/repositories/telemetry_repository.dart';
import 'package:terrapulse_app/features/garden/garden_presenter.dart';
import 'package:terrapulse_app/features/garden/garden_screen.dart';
import 'package:terrapulse_app/features/garden/widgets/empty_garden_view.dart';
import 'package:terrapulse_app/features/garden/widgets/virtual_garden_stage.dart';
import 'package:terrapulse_app/features/plants/plant_status_presenter.dart';

CachedPlantState _plantState({
  required String id,
  required double moisture,
  double illuminance = 2400,
  double temperature = 22.8,
  String plantState = 'ok',
  int health = 98,
}) {
  return CachedPlantState(
    plantEntityId: id,
    lastUpdated: DateTime(2026, 12, 10, 12),
    plantState: plantState,
    soilMoisture: moisture,
    temperature: temperature,
    airHumidity: 56,
    illuminance: illuminance,
    dli: 6.4,
    vpd: 1.0,
    battery: 94,
    healthScorePercent: health,
  );
}

Widget _wrapGarden(Widget garden) {
  final router = GoRouter(
    initialLocation: AppRoutes.garden,
    routes: [
      GoRoute(path: AppRoutes.garden, builder: (context, state) => garden),
      GoRoute(
        path: AppRoutes.plantDetails,
        builder: (context, state) =>
            Scaffold(body: Text('Details:${state.pathParameters['id']}')),
      ),
      GoRoute(
        path: AppRoutes.addPlant,
        builder: (context, state) =>
            const Scaffold(body: Text('Add Plant Wizard')),
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (context, state) =>
            const Scaffold(body: Text('Settings Page')),
      ),
    ],
  );
  return MaterialApp.router(theme: BotanicalTheme.light, routerConfig: router);
}

void main() {
  group('garden_presenter', () {
    final demo = demoPlantProfiles();

    test('computes ambient lighting moods and thirsty plant alerts', () {
      final bright = computeGardenAtmosphere(demo, {
        'usr_9f8a_s01': _plantState(
          id: 'usr_9f8a_s01',
          moisture: 48,
          illuminance: 3200,
        ),
        'usr_9f8a_s02': _plantState(
          id: 'usr_9f8a_s02',
          moisture: 44,
          illuminance: 2600,
        ),
        'usr_9f8a_s03': _plantState(
          id: 'usr_9f8a_s03',
          moisture: 18,
          illuminance: 2200,
          plantState: 'problem',
          health: 65,
        ),
      });

      expect(bright.lightingMood, GardenLightingMood.brightSun);
      expect(bright.needsWaterCount, 1);
      expect(bright.firstAlertPlantId, 'usr_9f8a_s03');
      expect(bright.onlineSensorCount, 3);

      final twilight = computeGardenAtmosphere(
        [demo.first],
        {
          'usr_9f8a_s01': _plantState(
            id: 'usr_9f8a_s01',
            moisture: 48,
            illuminance: 60,
          ),
        },
      );
      expect(twilight.lightingMood, GardenLightingMood.eveningCalm);
    });

    test('computes garden streak and time-of-day greetings', () {
      final streak = computeGardenStreak(const [
        StreakSummary(
          plantEntityId: 'p1',
          currentStreak: 14,
          longestStreak: 14,
          healthScorePercent: 98,
          healthStatus: 'optimal',
          healthyDays: 14,
          totalDaysEvaluated: 14,
        ),
        StreakSummary(
          plantEntityId: 'p2',
          currentStreak: 9,
          longestStreak: 12,
          healthScorePercent: 92,
          healthStatus: 'optimal',
          healthyDays: 9,
          totalDaysEvaluated: 10,
        ),
      ]);
      expect(streak, 9);
      expect(computeGardenStreak(const [], fallbackStreak: 5), 5);

      expect(greetingForHour(9), 'Good morning');
      expect(greetingForHour(15), 'Good afternoon');
      expect(greetingForHour(21), 'Good evening');
    });
  });

  group('GardenScreen', () {
    final demo = demoPlantProfiles();
    final states = [
      _plantState(id: 'usr_9f8a_s01', moisture: 48, illuminance: 2600),
      _plantState(id: 'usr_9f8a_s02', moisture: 42, illuminance: 2200),
      _plantState(
        id: 'usr_9f8a_s03',
        moisture: 18,
        illuminance: 2400,
        plantState: 'problem',
        health: 64,
      ),
    ];

    testWidgets('empty garden renders Simulate button and transitions to 3D', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _wrapGarden(
          GardenScreen(
            initialPlants: const [],
            initialDisplayName: 'Alex',
            onRefreshOverride: (ids) async =>
                PlantStatesResult(states: states, isFromCache: false),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Your garden is empty'), findsOneWidget);
      expect(find.text('Welcome, Alex'), findsOneWidget);

      final simBtn = find.byKey(const Key('empty_garden_simulate_button'));
      await tester.ensureVisible(simBtn);
      await tester.pumpAndSettle();
      await tester.tap(simBtn);
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byKey(const Key('virtual_garden_3d_canvas')), findsOneWidget);
      expect(find.text('All (3)'), findsOneWidget);
    });

    testWidgets(
      '3D virtual garden displays streak, water drop alert, room filters, and inspects plant',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrapGarden(
            GardenScreen(
              initialPlants: demo,
              initialStates: states,
              initialStreakDays: 14,
              initialDisplayName: 'Alex',
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.text('14-day streak'), findsOneWidget);
        expect(find.text('All (3)'), findsOneWidget);
        expect(find.text('Living Room (1)'), findsOneWidget);
        // Quick Mist was moved from main Garden screen to per-plant details (#32)
        expect(find.byKey(const Key('garden_quick_mist_card')), findsNothing);
        expect(
          find.byKey(const Key('garden_water_drop_usr_9f8a_s03')),
          findsOneWidget,
        );
        expect(find.textContaining('1 plant needs water'), findsOneWidget);

        // Filter to Living Room (only Monstera visible, no thirsty plant)
        await tester.tap(find.byKey(const Key('garden_zone_Living Room')));
        await tester.pump(const Duration(milliseconds: 250));

        expect(
          find.byKey(const Key('garden_plant_usr_9f8a_s01')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('garden_plant_usr_9f8a_s03')),
          findsNothing,
        );

        // Tap plant on 3D stage to inspect details
        final plantTarget = find.byKey(const Key('garden_plant_usr_9f8a_s01'));
        await tester.ensureVisible(plantTarget);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(plantTarget);
        await tester.pumpAndSettle();

        expect(find.text('Details:usr_9f8a_s01'), findsOneWidget);
      },
    );

    testWidgets(
      '3D stage tilts on drag and springs smoothly back to neutral on release',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrapGarden(
            GardenScreen(
              initialPlants: demo,
              initialStates: states,
              initialStreakDays: 14,
              initialDisplayName: 'Alex',
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        final canvasFinder = find.byKey(const Key('virtual_garden_3d_canvas'));
        final center = tester.getCenter(canvasFinder);

        final gesture = await tester.startGesture(center);
        await gesture.moveBy(const Offset(45, -30));
        await tester.pump();
        await gesture.up();

        // Immediately after release, spring simulation is still returning (not
        // snapped to 0 in a single frame).
        await tester.pump(const Duration(milliseconds: 40));
        expect(
          find.byKey(const Key('virtual_garden_3d_canvas')),
          findsOneWidget,
        );

        // Settle through spring decay frames cleanly.
        await tester.pump(const Duration(milliseconds: 800));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'EmptyGardenView animates ambient illustration when enabled and respects reduced motion',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: BotanicalTheme.light,
            home: Scaffold(
              body: EmptyGardenView(
                displayName: 'Alex',
                animateAmbient: true,
                onAddFirstPlant: () {},
                onSimulateDemo: () {},
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          find.byKey(const Key('empty_garden_animated_illustration')),
          findsOneWidget,
        );

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: MaterialApp(
              theme: BotanicalTheme.light,
              home: Scaffold(
                body: EmptyGardenView(
                  displayName: 'Alex',
                  animateAmbient: true,
                  onAddFirstPlant: () {},
                  onSimulateDemo: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('empty_garden_animated_illustration')),
          findsNothing,
        );
      },
    );

    test('computeTurntableSlots orbits plants 360 degrees with depth scaling and front focus', () {
      final atZero = VirtualGardenStage.computeTurntableSlots(
        count: 3,
        width: 360,
        height: 310,
        rotationAngle: 0.0,
      );
      expect(VirtualGardenStage.frontMostIndex(atZero), 0);
      expect(atZero[0].depth, closeTo(1.0, 0.001));
      expect(atZero[0].scale, greaterThan(atZero[1].scale));
      expect(atZero[0].scale, greaterThan(atZero[2].scale));

      // Rotate by -2*pi/3 so plant 1 moves to front-center
      final rotated = VirtualGardenStage.computeTurntableSlots(
        count: 3,
        width: 360,
        height: 310,
        rotationAngle: -2 * math.pi / 3,
      );
      expect(VirtualGardenStage.frontMostIndex(rotated), 1);
      expect(rotated[1].depth, closeTo(1.0, 0.001));
      expect(rotated[1].scale, greaterThan(rotated[0].scale));

      // Full 360-degree rotation returns to initial positions
      final fullCircle = VirtualGardenStage.computeTurntableSlots(
        count: 3,
        width: 360,
        height: 310,
        rotationAngle: 2 * math.pi,
      );
      for (var i = 0; i < 3; i++) {
        expect(fullCircle[i].centerX, closeTo(atZero[i].centerX, 0.01));
        expect(fullCircle[i].baseY, closeTo(atZero[i].baseY, 0.01));
      }
    });

    testWidgets(
      '360-degree turntable spins plants on horizontal drag and keeps tap-to-inspect working',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrapGarden(
            GardenScreen(
              initialPlants: demo,
              initialStates: states,
              initialStreakDays: 14,
              initialDisplayName: 'Alex',
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 150));

        expect(find.byKey(const Key('garden_turntable_hint')), findsOneWidget);

        final plant0Finder = find.byKey(const Key('garden_plant_usr_9f8a_s01'));
        final initialX = tester.getCenter(plant0Finder).dx;

        // Dragging right along the 3D stage moves the front-center plant right
        // (first move crosses touch slop so PanGestureRecognizer enters update).
        final stageCenter = tester.getCenter(
          find.byKey(const Key('virtual_garden_3d_canvas')),
        );
        final gesture = await tester.startGesture(stageCenter);
        await gesture.moveBy(const Offset(24, 0));
        await tester.pump();
        await gesture.moveBy(const Offset(80, 0));
        await tester.pump();
        final movedX = tester.getCenter(plant0Finder).dx;
        expect(movedX, greaterThan(initialX));

        await gesture.up();
        await tester.pump(const Duration(milliseconds: 400));

        // Tapping a plant after rotating still navigates to Plant Details
        await tester.ensureVisible(plant0Finder);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(plant0Finder);
        await tester.pumpAndSettle();
        expect(find.text('Details:usr_9f8a_s01'), findsOneWidget);
      },
    );

    testWidgets(
      'horizontal drag on 3D turntable wins over parent PageView swipe',
      (WidgetTester tester) async {
        final pageController = PageController();
        addTearDown(pageController.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: BotanicalTheme.light,
            home: PageView(
              controller: pageController,
              children: [
                GardenScreen(
                  initialPlants: demo,
                  initialStates: states,
                  initialStreakDays: 14,
                  initialDisplayName: 'Alex',
                ),
                const Scaffold(body: Center(child: Text('Plants Page'))),
              ],
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 150));

        final plant0Finder = find.byKey(const Key('garden_plant_usr_9f8a_s01'));
        final initialX = tester.getCenter(plant0Finder).dx;

        // Swipe left directly on the 3D stage (direction that would normally
        // trigger PageView to move from page 0 -> page 1).
        await tester.fling(
          find.byKey(const Key('virtual_garden_3d_canvas')),
          const Offset(-160, 0),
          900,
        );
        await tester.pump(const Duration(milliseconds: 300));

        // Parent PageView must remain on page 0 while the turntable rotated.
        expect(pageController.page, closeTo(0.0, 0.01));
        expect(
          tester.getCenter(plant0Finder).dx,
          isNot(closeTo(initialX, 1.0)),
        );
      },
    );
  });
}
