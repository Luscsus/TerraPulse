import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:terrapulse_app/app.dart';
import 'package:terrapulse_app/core/navigation/app_routes.dart';
import 'package:terrapulse_app/core/theme/botanical_motion.dart';
import 'package:terrapulse_app/core/theme/botanical_theme.dart';
import 'package:terrapulse_app/core/widgets/botanical_pressable.dart';
import 'package:terrapulse_app/core/widgets/staggered_entrance.dart';
import 'package:terrapulse_app/core/widgets/telemetry_status_badge.dart';

Widget _wrapWithMediaQuery(Widget child, {bool disableAnimations = false}) {
  return MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: MaterialApp(
      theme: BotanicalTheme.light,
      home: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  group('BotanicalMotion', () {
    testWidgets(
      'resolves durations and stagger delays normally and with reduced motion',
      (WidgetTester tester) async {
        late Duration normalDuration;
        late Duration clampedStagger;
        late Duration zeroStagger;

        await tester.pumpWidget(
          _wrapWithMediaQuery(
            Builder(
              builder: (context) {
                normalDuration = BotanicalMotion.duration(
                  context,
                  BotanicalMotion.medium,
                );
                zeroStagger = BotanicalMotion.staggerDelay(context, 0);
                clampedStagger = BotanicalMotion.staggerDelay(context, 25);
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(normalDuration, BotanicalMotion.medium);
        expect(zeroStagger, Duration.zero);
        expect(
          clampedStagger,
          BotanicalMotion.staggerStep * BotanicalMotion.maxStaggerIndex,
        );

        late Duration reducedDuration;
        late Duration reducedStagger;

        await tester.pumpWidget(
          _wrapWithMediaQuery(
            Builder(
              builder: (context) {
                reducedDuration = BotanicalMotion.duration(
                  context,
                  BotanicalMotion.medium,
                );
                reducedStagger = BotanicalMotion.staggerDelay(context, 3);
                return const SizedBox.shrink();
              },
            ),
            disableAnimations: true,
          ),
        );

        expect(reducedDuration, Duration.zero);
        expect(reducedStagger, Duration.zero);
      },
    );
  });

  group('BotanicalPressable', () {
    testWidgets(
      'scales down on press, restores on release, and fires inner tap',
      (WidgetTester tester) async {
        var tapped = false;

        await tester.pumpWidget(
          _wrapWithMediaQuery(
            BotanicalPressable(
              haptic: BotanicalHaptic.none,
              child: Material(
                child: InkWell(
                  key: const Key('pressable_target'),
                  onTap: () => tapped = true,
                  child: const SizedBox(width: 120, height: 48),
                ),
              ),
            ),
          ),
        );

        final center = tester.getCenter(
          find.byKey(const Key('pressable_target')),
        );
        final gesture = await tester.startGesture(center);
        await tester.pump();

        final pressedScaleWidget = tester.widget<AnimatedScale>(
          find.byType(AnimatedScale),
        );
        expect(pressedScaleWidget.scale, BotanicalMotion.pressedScale);

        await gesture.up();
        await tester.pumpAndSettle();

        final releasedScaleWidget = tester.widget<AnimatedScale>(
          find.byType(AnimatedScale),
        );
        expect(releasedScaleWidget.scale, 1.0);
        expect(tapped, isTrue);
      },
    );

    testWidgets('cancels press state when dragged beyond slop', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _wrapWithMediaQuery(
          const BotanicalPressable(
            haptic: BotanicalHaptic.none,
            child: SizedBox(key: Key('drag_target'), width: 120, height: 48),
          ),
        ),
      );

      final center = tester.getCenter(find.byKey(const Key('drag_target')));
      final gesture = await tester.startGesture(center);
      await tester.pump();
      expect(
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
        BotanicalMotion.pressedScale,
      );

      await gesture.moveBy(const Offset(0, 30));
      await tester.pump();
      expect(
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
        1.0,
      );

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('skips scale down when reduced motion is enabled', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _wrapWithMediaQuery(
          const BotanicalPressable(
            haptic: BotanicalHaptic.none,
            child: SizedBox(key: Key('reduced_target'), width: 120, height: 48),
          ),
          disableAnimations: true,
        ),
      );

      final center = tester.getCenter(find.byKey(const Key('reduced_target')));
      final gesture = await tester.startGesture(center);
      await tester.pump();

      expect(
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
        1.0,
      );

      await gesture.up();
      await tester.pumpAndSettle();
    });
  });

  group('StaggeredEntrance', () {
    testWidgets('fades in after stagger delay and settles cleanly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _wrapWithMediaQuery(
          const StaggeredEntrance(index: 2, child: Text('Staggered Card')),
        ),
      );

      final initialOpacity = tester.widget<Opacity>(find.byType(Opacity));
      expect(initialOpacity.opacity, 0.0);

      await tester.pumpAndSettle();

      final settledOpacity = tester.widget<Opacity>(find.byType(Opacity));
      expect(settledOpacity.opacity, 1.0);
    });

    testWidgets(
      'renders immediately without Opacity wrapper under reduced motion',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrapWithMediaQuery(
            const StaggeredEntrance(index: 3, child: Text('Instant Card')),
            disableAnimations: true,
          ),
        );

        expect(find.text('Instant Card'), findsOneWidget);
        expect(find.byType(Opacity), findsNothing);
      },
    );
  });

  group('TelemetryStatusBadge live pulse beacon', () {
    testWidgets('pulses for online tone when pulseDot is true', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _wrapWithMediaQuery(
          const TelemetryStatusBadge(
            label: 'Wi-Fi Ready',
            tone: TelemetryBadgeTone.online,
            showDot: true,
            pulseDot: true,
          ),
        ),
      );

      expect(find.byKey(const Key('telemetry_beacon_pulse')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const Key('telemetry_beacon_pulse')), findsOneWidget);
    });

    testWidgets('suppresses pulse under reduced motion and non-online tones', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _wrapWithMediaQuery(
          const TelemetryStatusBadge(
            label: 'Wi-Fi Ready',
            tone: TelemetryBadgeTone.online,
            showDot: true,
            pulseDot: true,
          ),
          disableAnimations: true,
        ),
      );
      expect(find.byKey(const Key('telemetry_beacon_pulse')), findsNothing);

      await tester.pumpWidget(
        _wrapWithMediaQuery(
          const TelemetryStatusBadge(
            label: 'Offline',
            tone: TelemetryBadgeTone.offline,
            showDot: true,
            pulseDot: true,
          ),
        ),
      );
      expect(find.byKey(const Key('telemetry_beacon_pulse')), findsNothing);
    });
  });

  group('BotanicalPageTransitions in GoRouter', () {
    testWidgets('uses custom modal slide-up transition for /add-plant', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const TerraPulseApp());
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('nav_add_plant_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(SlideTransition), findsWidgets);
      expect(find.byType(FadeTransition), findsWidgets);

      await tester.pumpAndSettle();
      expect(find.text('Add Sensor'), findsOneWidget);
    });

    testWidgets('renders /plants/:id cleanly with shared-axis transition', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        TerraPulseApp(
          initialLocation: AppRoutes.plantDetailsPath('monstera_01'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Plant Details'), findsOneWidget);
      expect(find.text('monstera_01'), findsOneWidget);
    });

    testWidgets('respects reduced motion during /add-plant navigation', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: TerraPulseApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('nav_add_plant_button')));
      await tester.pumpAndSettle();

      expect(find.text('Add Sensor'), findsOneWidget);
    });
  });
}
