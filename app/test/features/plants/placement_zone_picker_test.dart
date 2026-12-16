import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:terrapulse_app/core/theme/botanical_theme.dart';
import 'package:terrapulse_app/data/local/plant_profile_box.dart';
import 'package:terrapulse_app/features/plants/widgets/placement_zone_picker.dart';

PlantProfile _plant(String id, String zone) => PlantProfile(
  plantEntityId: id,
  customName: id,
  placementZone: zone,
  speciesPid: 'ficus lyrata',
  imageUrl: '',
  avatarStyleId: 0,
  minSoilMoist: 0,
  maxSoilMoist: 0,
  minTemp: 0,
  maxTemp: 0,
  minEnvHumid: 0,
  maxEnvHumid: 0,
  minLightLux: 0,
  maxLightLux: 0,
  minDli: 0,
  maxDli: 0,
);

void main() {
  test('known zones keep defaults first and add used zones once', () {
    final zones = knownPlacementZones([
      _plant('a', 'Kitchen'),
      _plant('b', 'living room'),
      _plant('c', ' kitchen '),
      _plant('d', 'Bedroom'),
      _plant('e', ''),
    ]);

    expect(zones, ['Living Room', 'Balcony', 'Office', 'Bedroom', 'Kitchen']);
  });

  test('canonicalZone reuses an existing spelling', () {
    expect(canonicalZone(defaultPlacementZones, ' balcony '), 'Balcony');
    expect(canonicalZone(defaultPlacementZones, ' Kitchen '), 'Kitchen');
  });

  testWidgets('New zone dialog returns the typed zone', (tester) async {
    String? created;
    var selected = 'Living Room';
    await tester.pumpWidget(
      MaterialApp(
        theme: BotanicalTheme.light,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => PlacementZonePicker(
              zones: [...defaultPlacementZones, ?created],
              selected: selected,
              onSelected: (zone) => setState(() => selected = zone),
              onZoneCreated: (zone) => setState(() {
                created = zone;
                selected = zone;
              }),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('zone_new_zone_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('new_zone_confirm_button')));
    await tester.pump();
    expect(find.text('Enter a name for the zone.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('new_zone_field')),
      '  Kitchen ',
    );
    await tester.tap(find.byKey(const Key('new_zone_confirm_button')));
    await tester.pumpAndSettle();

    expect(created, 'Kitchen');
    final chip = tester.widget<ChoiceChip>(
      find.byKey(const Key('zone_zone_Kitchen')),
    );
    expect(chip.selected, isTrue);
  });
}
