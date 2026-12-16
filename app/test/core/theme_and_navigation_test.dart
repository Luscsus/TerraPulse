import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:terrapulse_app/app.dart';
import 'package:terrapulse_app/core/navigation/app_routes.dart';
import 'package:terrapulse_app/core/theme/botanical_colors.dart';
import 'package:terrapulse_app/core/theme/botanical_icons.dart';
import 'package:terrapulse_app/core/theme/botanical_theme.dart';
import 'package:terrapulse_app/core/theme/botanical_typography.dart';
import 'package:terrapulse_app/core/widgets/terrapulse_bottom_nav.dart';

void main() {
  group('BotanicalTheme', () {
    test('exposes exact Botanical Precision colors and typography', () {
      final theme = BotanicalTheme.light;

      expect(theme.useMaterial3, isTrue);
      expect(theme.colorScheme.primary, BotanicalColors.primary);
      expect(
        theme.colorScheme.primaryContainer,
        BotanicalColors.primaryContainer,
      );
      expect(theme.colorScheme.secondary, BotanicalColors.secondary);
      expect(theme.colorScheme.tertiary, BotanicalColors.tertiary);
      expect(theme.colorScheme.error, BotanicalColors.error);
      expect(theme.colorScheme.surface, BotanicalColors.surface);
      expect(theme.colorScheme.onSurface, BotanicalColors.onSurface);
      expect(theme.scaffoldBackgroundColor, BotanicalColors.surface);

      expect(
        theme.textTheme.headlineLarge?.fontFamily,
        BotanicalTypography.displayFontFamily,
      );
      expect(
        theme.textTheme.bodyMedium?.fontFamily,
        BotanicalTypography.bodyFontFamily,
      );

      final semantics = theme.extension<BotanicalSemanticColors>();
      expect(semantics, isNotNull);
      expect(semantics!.mintWash, BotanicalColors.mintWash);
      expect(semantics.botanicalBorder, BotanicalColors.botanicalBorder);
      expect(semantics.alertAmber, BotanicalColors.alertAmber);
    });
  });

  group('TerraPulse navigation', () {
    testWidgets('switches between Garden, Plants, and Settings tabs', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const TerraPulseApp());
      await tester.pumpAndSettle();

      expect(find.text('Your garden is empty'), findsOneWidget);

      await tester.tap(find.byKey(const Key('nav_tab_plants')));
      await tester.pumpAndSettle();
      expect(find.text('My Plants'), findsOneWidget);

      await tester.tap(find.byKey(const Key('nav_tab_settings')));
      await tester.pumpAndSettle();
      expect(find.text('ACCOUNT & CLOUD BACKUP'), findsOneWidget);
      expect(find.text('Local Profile Active'), findsOneWidget);

      await tester.tap(find.byKey(const Key('nav_tab_garden')));
      await tester.pumpAndSettle();
      expect(find.text('Your garden is empty'), findsOneWidget);
    });

    testWidgets('opens Add Sensor & Plant wizard from center + button', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const TerraPulseApp());
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('nav_add_plant_button')));
      await tester.pumpAndSettle();

      expect(find.text('Add Sensor'), findsOneWidget);
      expect(find.text('Sensor Hardware Sync'), findsOneWidget);
    });

    testWidgets('opens Add Sensor & Plant wizard from empty garden CTA', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const TerraPulseApp());
      await tester.pumpAndSettle();

      final cta = find.byKey(const Key('empty_garden_add_plant_button'));
      await tester.ensureVisible(cta);
      await tester.pumpAndSettle();
      await tester.tap(cta);
      await tester.pumpAndSettle();

      expect(find.text('Add Sensor'), findsOneWidget);
    });

    testWidgets('profile button in header navigates to Settings', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const TerraPulseApp());
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('appbar_profile_button')));
      await tester.pumpAndSettle();

      expect(find.text('ACCOUNT & CLOUD BACKUP'), findsOneWidget);
    });

    testWidgets('direct route to /plants/:id renders PlantDetailsScreen', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        TerraPulseApp(
          initialLocation: AppRoutes.plantDetailsPath('usr_9f8a_s01'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Plant Details'), findsOneWidget);
      expect(find.text('usr_9f8a_s01'), findsOneWidget);
    });
  });

  group('TerraPulseBottomNav (Botanical Dock)', () {
    test('uses distinct semantic glyphs for navigation and filtering', () {
      expect(BotanicalGlyph.settings, isNot(equals(BotanicalGlyph.filter)));
      expect(BotanicalGlyph.garden, isNot(equals(BotanicalGlyph.plants)));
    });

    testWidgets(
      'morphs active fillProgress and slides indicator across tabs and pageProgress',
      (WidgetTester tester) async {
        var selectedTab = 0;

        BotanicalIcon findGlyph(BotanicalGlyph glyph) {
          return tester
              .widgetList<BotanicalIcon>(find.byType(BotanicalIcon))
              .firstWhere((icon) => icon.glyph == glyph);
        }

        Widget buildHarness({required int index, double? progress}) {
          return MaterialApp(
            theme: BotanicalTheme.light,
            home: Scaffold(
              body: const SizedBox.expand(),
              bottomNavigationBar: TerraPulseBottomNav(
                currentIndex: index,
                pageProgress: progress,
                onSelectTab: (i) => selectedTab = i,
                onAddPlantTap: () {},
              ),
            ),
          );
        }

        await tester.pumpWidget(buildHarness(index: 0));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('nav_botanical_dock')), findsOneWidget);
        expect(findGlyph(BotanicalGlyph.garden).fillProgress, 1.0);
        expect(findGlyph(BotanicalGlyph.plants).fillProgress, 0.0);
        expect(findGlyph(BotanicalGlyph.settings).fillProgress, 0.0);

        final leftAt0 = tester
            .getTopLeft(find.byKey(const Key('nav_sliding_indicator')))
            .dx;

        // Continuous mid-swipe progress between Garden (0) and Plants (1)
        await tester.pumpWidget(buildHarness(index: 0, progress: 0.5));
        await tester.pump();
        final leftAtHalf = tester
            .getTopLeft(find.byKey(const Key('nav_sliding_indicator')))
            .dx;
        expect(leftAtHalf, greaterThan(leftAt0));
        expect(
          findGlyph(BotanicalGlyph.garden).fillProgress,
          closeTo(0.5, 0.01),
        );
        expect(
          findGlyph(BotanicalGlyph.plants).fillProgress,
          closeTo(0.5, 0.01),
        );

        // Settled on Settings (2)
        await tester.pumpWidget(buildHarness(index: 2));
        await tester.pumpAndSettle();
        final leftAt2 = tester
            .getTopLeft(find.byKey(const Key('nav_sliding_indicator')))
            .dx;
        expect(leftAt2, greaterThan(leftAtHalf));
        expect(findGlyph(BotanicalGlyph.settings).fillProgress, 1.0);
        expect(findGlyph(BotanicalGlyph.garden).fillProgress, 0.0);

        await tester.tap(find.byKey(const Key('nav_tab_plants')));
        expect(selectedTab, 1);
      },
    );

    testWidgets('renders cleanly without overflow on narrow 320px screens', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: BotanicalTheme.light,
          home: Scaffold(
            body: const SizedBox.expand(),
            bottomNavigationBar: TerraPulseBottomNav(
              currentIndex: 1,
              onSelectTab: (_) {},
              onAddPlantTap: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('nav_botanical_dock')), findsOneWidget);
      expect(find.byKey(const Key('nav_add_plant_button')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Swipe tab navigation (#23)', () {
    testWidgets(
      'swipes left and right between Garden, Plants, and Settings while syncing bottom dock',
      (WidgetTester tester) async {
        BotanicalIcon findNavGlyph(BotanicalGlyph glyph) {
          return tester
              .widgetList<BotanicalIcon>(
                find.descendant(
                  of: find.byKey(const Key('nav_botanical_dock')),
                  matching: find.byType(BotanicalIcon),
                ),
              )
              .firstWhere((icon) => icon.glyph == glyph);
        }

        await tester.pumpWidget(const TerraPulseApp());
        await tester.pumpAndSettle();

        expect(find.text('Your garden is empty'), findsOneWidget);
        expect(findNavGlyph(BotanicalGlyph.garden).fillProgress, 1.0);
        final indicatorAtGarden = tester
            .getTopLeft(find.byKey(const Key('nav_sliding_indicator')))
            .dx;

        // Swipe left: Garden -> Plants
        await tester.fling(
          find.byKey(const Key('shell_swipe_page_view')),
          const Offset(-350, 0),
          1200,
        );
        await tester.pumpAndSettle();

        expect(find.text('My Plants'), findsOneWidget);
        expect(findNavGlyph(BotanicalGlyph.plants).fillProgress, 1.0);
        final indicatorAtPlants = tester
            .getTopLeft(find.byKey(const Key('nav_sliding_indicator')))
            .dx;
        expect(indicatorAtPlants, greaterThan(indicatorAtGarden));

        // Swipe left: Plants -> Settings
        await tester.fling(
          find.byKey(const Key('shell_swipe_page_view')),
          const Offset(-350, 0),
          1200,
        );
        await tester.pumpAndSettle();

        expect(find.text('ACCOUNT & CLOUD BACKUP'), findsOneWidget);
        expect(findNavGlyph(BotanicalGlyph.settings).fillProgress, 1.0);
        final indicatorAtSettings = tester
            .getTopLeft(find.byKey(const Key('nav_sliding_indicator')))
            .dx;
        expect(indicatorAtSettings, greaterThan(indicatorAtPlants));

        // Swipe right: Settings -> Plants -> Garden
        await tester.fling(
          find.byKey(const Key('shell_swipe_page_view')),
          const Offset(350, 0),
          1200,
        );
        await tester.pumpAndSettle();
        expect(find.text('My Plants'), findsOneWidget);

        await tester.fling(
          find.byKey(const Key('shell_swipe_page_view')),
          const Offset(350, 0),
          1200,
        );
        await tester.pumpAndSettle();
        expect(find.text('Your garden is empty'), findsOneWidget);
        expect(findNavGlyph(BotanicalGlyph.garden).fillProgress, 1.0);
      },
    );

    testWidgets(
      'tracks finger drag in real time on sliding indicator and duotone icon fills',
      (WidgetTester tester) async {
        BotanicalIcon findNavGlyph(BotanicalGlyph glyph) {
          return tester
              .widgetList<BotanicalIcon>(
                find.descendant(
                  of: find.byKey(const Key('nav_botanical_dock')),
                  matching: find.byType(BotanicalIcon),
                ),
              )
              .firstWhere((icon) => icon.glyph == glyph);
        }

        await tester.pumpWidget(const TerraPulseApp());
        await tester.pumpAndSettle();

        final indicatorStart = tester
            .getTopLeft(find.byKey(const Key('nav_sliding_indicator')))
            .dx;
        final pageViewCenter = tester.getCenter(
          find.byKey(const Key('shell_swipe_page_view')),
        );
        final pageViewWidth = tester
            .getSize(find.byKey(const Key('shell_swipe_page_view')))
            .width;

        // Drag halfway across screen without releasing yet (first move crosses
        // touch slop so DragStartBehavior.start begins scrolling smoothly).
        final gesture = await tester.startGesture(pageViewCenter);
        await gesture.moveBy(const Offset(-24, 0));
        await tester.pump();
        await gesture.moveBy(Offset(-pageViewWidth * 0.45, 0));
        await tester.pump();

        final indicatorMid = tester
            .getTopLeft(find.byKey(const Key('nav_sliding_indicator')))
            .dx;
        expect(indicatorMid, greaterThan(indicatorStart));
        expect(
          findNavGlyph(BotanicalGlyph.garden).fillProgress,
          inExclusiveRange(0.0, 1.0),
        );
        expect(
          findNavGlyph(BotanicalGlyph.plants).fillProgress,
          inExclusiveRange(0.0, 1.0),
        );

        await gesture.up();
        await tester.pumpAndSettle();
      },
    );

    testWidgets('supports multi-tab jump under reduced motion cleanly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: TerraPulseApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('nav_tab_settings')));
      await tester.pumpAndSettle();

      expect(find.text('ACCOUNT & CLOUD BACKUP'), findsOneWidget);
    });
  });
}
