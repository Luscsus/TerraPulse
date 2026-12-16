import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:terrapulse_app/core/navigation/app_routes.dart';
import 'package:terrapulse_app/core/network/open_plantbook_client.dart';
import 'package:terrapulse_app/core/network/sensor_provisioning_client.dart';
import 'package:terrapulse_app/core/theme/botanical_theme.dart';
import 'package:terrapulse_app/data/local/hive_storage.dart';
import 'package:terrapulse_app/data/models/plant_species.dart';
import 'package:terrapulse_app/data/repositories/plant_repository.dart';
import 'package:terrapulse_app/features/onboarding_wizard/add_plant_wizard_controller.dart';
import 'package:terrapulse_app/features/onboarding_wizard/add_plant_wizard_screen.dart';
import 'package:terrapulse_app/features/plants/edit_plant_controller.dart';
import 'package:terrapulse_app/features/plants/edit_plant_screen.dart';

import '../../support/fakes.dart';

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

/// OpenPlantbook fake with a Ficus search hit and Ficus thresholds.
OpenPlantbookClient _openPlantbook({bool offline = false}) =>
    OpenPlantbookClient(
      baseUrl: 'https://opb.example.test/api/v1',
      clientId: 'id',
      clientSecret: 'secret',
      httpClient: MockClient((request) async {
        if (offline) {
          throw http.ClientException('offline');
        }
        final path = request.url.path;
        if (path.endsWith('/token/')) {
          return _json({'access_token': 'abc', 'expires_in': 3600});
        }
        if (path.endsWith('/plant/search')) {
          return _json({
            'count': 1,
            'results': [
              {
                'pid': 'ficus lyrata',
                'display_pid': 'Ficus lyrata',
                'alias': 'fiddle leaf fig',
                'category': 'Moraceae',
              },
            ],
          });
        }
        return _json({
          'pid': 'ficus lyrata',
          'display_pid': 'Ficus lyrata',
          'alias': 'fiddle leaf fig',
          'min_soil_moist': 20,
          'max_soil_moist': 55,
          'min_temp': 15,
          'max_temp': 30,
          'image_url': 'https://example.test/ficus.jpg',
        });
      }),
    );

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('terrapulse_edit_');
    Hive.init(tempDir.path);
    await HiveStorage.openBoxes();
  });

  tearDown(() async {
    await HiveStorage.close();
    await tempDir.delete(recursive: true);
  });

  PlantRepository repository({bool offline = false}) => PlantRepository(
    plantBox: HiveStorage.plantProfileBox,
    stateBox: HiveStorage.cachedPlantStateBox,
    openPlantbookClient: _openPlantbook(offline: offline),
  );

  group('PlantRepository.updatePlant', () {
    test('a new species downloads its thresholds and keeps the id', () async {
      final plants = repository();
      await plants.savePlantProfile(testPlant());

      final updated = await plants.updatePlant(
        'usr_1a2b3c4d_s01',
        customName: 'Office Fig',
        placementZone: 'Office',
        speciesPid: 'ficus lyrata',
      );

      expect(updated.plantEntityId, 'usr_1a2b3c4d_s01');
      expect(updated.customName, 'Office Fig');
      expect(updated.placementZone, 'Office');
      expect(updated.speciesPid, 'ficus lyrata');
      expect(updated.minSoilMoist, 20.0);
      expect(updated.imageUrl, 'https://example.test/ficus.jpg');
      expect(plants.getPlant('usr_1a2b3c4d_s01')!.maxTemp, 30.0);
    });
  });

  group('EditPlantController', () {
    test('saves nickname and a custom zone without OpenPlantbook', () async {
      final plants = repository(offline: true);
      await plants.savePlantProfile(testPlant());
      final controller = EditPlantController(
        plantRepository: plants,
        plant: plants.getPlant('usr_1a2b3c4d_s01')!,
      );
      expect(controller.canSave, isFalse);

      controller.setNickname('  Big Monstera ');
      controller.addPlacementZone('Kitchen');
      expect(controller.zones.last, 'Kitchen');
      expect(controller.canSave, isTrue);

      final saved = await controller.save();
      expect(saved!.customName, 'Big Monstera');
      expect(saved.placementZone, 'Kitchen');
      expect(saved.minSoilMoist, 40.0);
    });

    test('changing species needs OpenPlantbook and reports offline', () async {
      final plants = repository(offline: true);
      await plants.savePlantProfile(testPlant());
      final controller = EditPlantController(
        plantRepository: plants,
        plant: plants.getPlant('usr_1a2b3c4d_s01')!,
      );

      controller.startChangingSpecies();
      await controller.searchSpecies('ficus');
      expect(controller.searchError, isNotNull);

      final online = EditPlantController(
        plantRepository: repository(),
        plant: plants.getPlant('usr_1a2b3c4d_s01')!,
      );
      online.startChangingSpecies();
      await online.searchSpecies('ficus');
      online.selectSpecies(online.searchResults.single);
      expect(online.speciesPid, 'ficus lyrata');
      expect(online.canSave, isTrue);

      // A species outside the offline catalog cannot be loaded offline.
      final failing =
          EditPlantController(
            plantRepository: plants,
            plant: plants.getPlant('usr_1a2b3c4d_s01')!,
          )..selectSpecies(
            const PlantSpeciesSummary(
              pid: 'rarissima obscura',
              displayPid: 'Rarissima obscura',
              alias: 'rare plant',
            ),
          );
      expect(await failing.save(), isNull);
      expect(failing.saveError, contains('No internet'));
      expect(
        plants.getPlant('usr_1a2b3c4d_s01')!.speciesPid,
        'monstera deliciosa',
      );
    });

    test('keeps a zone that is not in the known list', () async {
      final plants = repository();
      await plants.savePlantProfile(
        testPlant().copyWith(placementZone: 'Hallway'),
      );
      final controller = EditPlantController(
        plantRepository: plants,
        plant: plants.getPlant('usr_1a2b3c4d_s01')!,
      );
      expect(controller.zones, contains('Hallway'));
      expect(controller.placementZone, 'Hallway');
    });
  });

  group('EditPlantScreen', () {
    testWidgets('edits name and zone, then returns to the details', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      late PlantRepository plants;
      late EditPlantController controller;
      await tester.runAsync(() async {
        plants = repository();
        await plants.savePlantProfile(testPlant());
        controller = EditPlantController(
          plantRepository: plants,
          plant: plants.getPlant('usr_1a2b3c4d_s01')!,
        );
      });

      final router = GoRouter(
        initialLocation: '/details',
        routes: [
          GoRoute(
            path: '/details',
            builder: (context, state) => Scaffold(
              body: TextButton(
                onPressed: () => context.push('/edit'),
                child: const Text('Open editor'),
              ),
            ),
          ),
          GoRoute(
            path: '/edit',
            builder: (context, state) => EditPlantScreen(
              plantEntityId: 'usr_1a2b3c4d_s01',
              controller: controller,
            ),
          ),
          GoRoute(
            path: AppRoutes.addPlant,
            builder: (context, state) =>
                Text('wizard for ${state.uri.queryParameters['plant']}'),
          ),
        ],
      );
      await tester.pumpWidget(
        MaterialApp.router(theme: BotanicalTheme.light, routerConfig: router),
      );
      await tester.tap(find.text('Open editor'));
      await tester.pumpAndSettle();

      expect(find.text('Edit Plant'), findsOneWidget);
      expect(find.byKey(const Key('edit_plant_species_name')), findsOneWidget);
      expect(controller.canSave, isFalse);

      // The zone chips sit in the first card, already on screen.
      await tester.tap(find.byKey(const Key('edit_plant_zone_Office')));
      await tester.pumpAndSettle();
      expect(controller.placementZone, 'Office');
      await tester.enterText(
        find.byKey(const Key('edit_plant_nickname_field')),
        'Office Monstera',
      );
      await tester.pump();

      final save = find.byKey(const Key('edit_plant_save_button'));
      await tester.drag(find.byType(ListView), const Offset(0, -1200));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(save);
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();

      expect(find.text('Open editor'), findsOneWidget);
      final stored = plants.getPlant('usr_1a2b3c4d_s01')!;
      expect(stored.customName, 'Office Monstera');
      expect(stored.placementZone, 'Office');
    });
  });

  group('Reconfigure sensor', () {
    test('keeps the existing plant id and has two steps', () async {
      final controller = AddPlantWizardController(
        provisioningClient: SensorProvisioningClient(
          httpClient: MockClient((_) async => http.Response('SoilSens', 200)),
        ),
        plantRepository: repository(),
        localUserId: 'usr_1a2b3c4d',
        reconfigurePlantEntityId: 'usr_1a2b3c4d_s07',
      );

      expect(controller.plantEntityId, 'usr_1a2b3c4d_s07');
      expect(controller.isReconfiguringSensor, isTrue);
      expect(controller.stepCount, 2);
    });

    test('path carries the plant id as a query parameter', () {
      expect(
        AppRoutes.reconfigureSensorPath('usr_1a2b3c4d_s07'),
        '/add-plant?plant=usr_1a2b3c4d_s07',
      );
      expect(
        AppRoutes.editPlantPath('usr_1a2b3c4d_s07'),
        '/plants/usr_1a2b3c4d_s07/edit',
      );
    });

    testWidgets('wizard shows two steps and finishes with Done', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      final controller = AddPlantWizardController(
        provisioningClient: SensorProvisioningClient(
          httpClient: MockClient((request) async {
            return http.Response(
              request.method == 'GET' ? 'SoilSens-V5W' : 'saved',
              200,
            );
          }),
        ),
        plantRepository: repository(),
        localUserId: 'usr_1a2b3c4d',
        reconfigurePlantEntityId: 'usr_1a2b3c4d_s07',
      );
      final router = GoRouter(
        initialLocation: '/edit',
        routes: [
          GoRoute(
            path: '/edit',
            builder: (context, state) => Scaffold(
              body: TextButton(
                onPressed: () => context.push(AppRoutes.addPlant),
                child: const Text('Edit screen'),
              ),
            ),
          ),
          GoRoute(
            path: AppRoutes.addPlant,
            builder: (context, state) =>
                AddPlantWizardScreen(controller: controller),
          ),
        ],
      );
      await tester.pumpWidget(
        MaterialApp.router(theme: BotanicalTheme.light, routerConfig: router),
      );
      await tester.tap(find.text('Edit screen'));
      await tester.pumpAndSettle();

      expect(find.text('Reconfigure Sensor'), findsOneWidget);
      expect(find.text('Step 1 of 2'), findsOneWidget);
      expect(
        find.byKey(const Key('wizard_skip_provisioning_button')),
        findsNothing,
      );
      expect(find.byKey(const Key('wizard_step_profile')), findsNothing);

      await tester.runAsync(controller.checkSensorLink);
      controller.continueToNetwork();
      await tester.runAsync(
        () => controller.provisionSensor(ssid: 'Home', password: 'pw'),
      );
      await tester.pumpAndSettle();

      await _tapVisible(tester, find.byKey(const Key('wizard_done_button')));
      expect(find.text('Edit screen'), findsOneWidget);
    });
  });
}
