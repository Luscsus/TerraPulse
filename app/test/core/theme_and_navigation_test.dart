import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:terrapulse_app/app.dart';
import 'package:terrapulse_app/core/navigation/app_routes.dart';
import 'package:terrapulse_app/core/theme/botanical_colors.dart';
import 'package:terrapulse_app/core/theme/botanical_theme.dart';
import 'package:terrapulse_app/core/theme/botanical_typography.dart';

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
      expect(find.text('Profile & Sync'), findsOneWidget);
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

      expect(find.text('Add Sensor & Plant'), findsOneWidget);
      expect(find.text('Guided Sensor Setup'), findsOneWidget);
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

      expect(find.text('Add Sensor & Plant'), findsOneWidget);
    });

    testWidgets('profile button in header navigates to Settings', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const TerraPulseApp());
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('appbar_profile_button')));
      await tester.pumpAndSettle();

      expect(find.text('Profile & Sync'), findsOneWidget);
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
}
