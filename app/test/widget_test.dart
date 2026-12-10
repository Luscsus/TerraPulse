import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:terrapulse_app/app.dart';

void main() {
  testWidgets('TerraPulse starts on Garden screen with bottom navigation', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const TerraPulseApp());
    await tester.pumpAndSettle();

    expect(find.text('TERRAPULSE LIVE'), findsOneWidget);
    expect(find.text('Your garden is empty'), findsOneWidget);
    expect(find.text('Add Your First Plant'), findsOneWidget);
    expect(find.byKey(const Key('nav_tab_garden')), findsOneWidget);
    expect(find.byKey(const Key('nav_tab_plants')), findsOneWidget);
    expect(find.byKey(const Key('nav_add_plant_button')), findsOneWidget);
    expect(find.byKey(const Key('nav_tab_settings')), findsOneWidget);
  });
}
