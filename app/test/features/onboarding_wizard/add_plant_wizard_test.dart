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
import 'package:terrapulse_app/data/local/cached_plant_state_box.dart';
import 'package:terrapulse_app/data/local/hive_storage.dart';
import 'package:terrapulse_app/data/local/plant_profile_box.dart';
import 'package:terrapulse_app/data/repositories/plant_repository.dart';
import 'package:terrapulse_app/features/onboarding_wizard/add_plant_wizard_controller.dart';
import 'package:terrapulse_app/features/onboarding_wizard/add_plant_wizard_screen.dart';
import 'package:terrapulse_app/features/plants/plant_details_presenter.dart';
import 'package:terrapulse_app/features/plants/plant_status_presenter.dart';

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

/// OpenPlantbook fake: token, one search hit and Monstera thresholds.
OpenPlantbookClient _openPlantbook() => OpenPlantbookClient(
  baseUrl: 'https://opb.example.test/api/v1',
  clientId: 'id',
  clientSecret: 'secret',
  httpClient: MockClient((request) async {
    final path = request.url.path;
    if (path.endsWith('/token/')) {
      return _json({'access_token': 'abc', 'expires_in': 3600});
    }
    if (path.endsWith('/plant/search')) {
      return _json({
        'count': 1,
        'results': [
          {
            'pid': 'monstera deliciosa',
            'display_pid': 'Monstera deliciosa',
            'alias': 'monstera deliciosa',
            'category': 'Araceae',
          },
        ],
      });
    }
    return _json({
      'pid': 'monstera deliciosa',
      'display_pid': 'Monstera deliciosa',
      'alias': 'monstera deliciosa',
      'min_soil_moist': 15,
      'max_soil_moist': 60,
      'min_temp': 12,
      'max_temp': 32,
      'max_light_mmol': 7200,
      'min_light_mmol': 2500,
    });
  }),
);

SensorProvisioningClient _sensor({
  bool reachable = true,
  int submitStatus = 200,
  void Function(http.Request)? onSubmit,
}) => SensorProvisioningClient(
  httpClient: MockClient((request) async {
    if (request.method == 'GET') {
      return http.Response(reachable ? 'SoilSens-V5W' : 'other', 200);
    }
    onSubmit?.call(request);
    return http.Response('saved', submitStatus);
  }),
);

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

void _usePhoneSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  late Directory tempDir;
  late PlantRepository plants;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('terrapulse_wizard_');
    Hive.init(tempDir.path);
    await HiveStorage.openBoxes();
    plants = PlantRepository(
      plantBox: HiveStorage.plantProfileBox,
      stateBox: HiveStorage.cachedPlantStateBox,
      openPlantbookClient: _openPlantbook(),
    );
  });

  tearDown(() async {
    await HiveStorage.close();
    await tempDir.delete(recursive: true);
  });

  group('nextPlantEntityId', () {
    test('starts at s01 and continues after the highest suffix', () {
      expect(nextPlantEntityId('usr_9f8a', const []), 'usr_9f8a_s01');
      expect(
        nextPlantEntityId('usr_9f8a', const [
          'usr_9f8a_s01',
          'usr_9f8a_s04',
          'demo_plant',
        ]),
        'usr_9f8a_s05',
      );
    });
  });

  group('AddPlantWizardController', () {
    test('runs link check, provisioning and save', () async {
      late http.Request submitted;
      final controller = AddPlantWizardController(
        provisioningClient: _sensor(onSubmit: (r) => submitted = r),
        plantRepository: plants,
        localUserId: 'usr_1a2b3c4d',
      );
      expect(controller.plantEntityId, 'usr_1a2b3c4d_s01');

      controller.continueToNetwork();
      expect(controller.step, WizardStep.hardwareSync);

      await controller.checkSensorLink();
      expect(controller.linkStatus, SensorLinkStatus.connected);
      controller.continueToNetwork();
      expect(controller.step, WizardStep.network);

      expect(
        await controller.provisionSensor(ssid: '  ', password: 'x'),
        isFalse,
      );
      expect(
        await controller.provisionSensor(ssid: 'Home 2.4G', password: 'pw'),
        isTrue,
      );
      expect(submitted.bodyFields['nodeName'], 'usr_1a2b3c4d_s01');
      expect(submitted.bodyFields['ssid'], 'Home 2.4G');

      controller.continueToPlantProfile();
      expect(controller.step, WizardStep.plantProfile);
      expect(controller.canSave, isFalse);

      await controller.searchSpecies('monstera');
      expect(controller.searchResults.single.displayPid, 'Monstera deliciosa');
      controller.selectSpecies(controller.searchResults.single);
      controller.setNickname('Living Room Monstera');
      controller.setPlacementZone('Balcony');

      final saved = await controller.savePlant();
      expect(saved, isNotNull);
      final stored = plants.getPlant('usr_1a2b3c4d_s01')!;
      expect(stored.customName, 'Living Room Monstera');
      expect(stored.placementZone, 'Balcony');
      expect(stored.speciesPid, 'monstera deliciosa');
      expect(stored.maxSoilMoist, 60.0);
      expect(stored.maxDli, closeTo(25.92, 0.001));
    });

    test('reports unreachable sensor and rejected configuration', () async {
      final controller = AddPlantWizardController(
        provisioningClient: _sensor(reachable: false, submitStatus: 500),
        plantRepository: plants,
        localUserId: 'usr_1a2b3c4d',
      );

      await controller.checkSensorLink();
      expect(controller.linkStatus, SensorLinkStatus.notFound);

      expect(
        await controller.provisionSensor(ssid: 'Home', password: 'pw'),
        isFalse,
      );
      expect(controller.provisioningStatus, ProvisioningStatus.failed);
      expect(controller.provisioningError, isNotNull);
    });

    test('custom placement zones are added once and selected', () {
      final controller = AddPlantWizardController(
        provisioningClient: _sensor(),
        plantRepository: plants,
        localUserId: 'usr_1a2b3c4d',
      );
      expect(controller.zones, ['Living Room', 'Balcony', 'Office']);

      controller.addPlacementZone('  Kitchen ');
      controller.addPlacementZone('kitchen');
      controller.addPlacementZone('balcony');

      expect(controller.zones, ['Living Room', 'Balcony', 'Office', 'Kitchen']);
      expect(controller.placementZone, 'Balcony');
    });

    test('numbers new plants after existing ones', () async {
      await plants.savePlantProfile(
        const PlantProfile(
          plantEntityId: 'usr_1a2b3c4d_s01',
          customName: 'Ficus',
          placementZone: 'Office',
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
        ),
      );

      final controller = AddPlantWizardController(
        provisioningClient: _sensor(),
        plantRepository: plants,
        localUserId: 'usr_1a2b3c4d',
      );

      expect(controller.plantEntityId, 'usr_1a2b3c4d_s02');
    });
  });

  group('AddPlantWizardScreen', () {
    Widget wrap(AddPlantWizardController controller) {
      final router = GoRouter(
        initialLocation: AppRoutes.addPlant,
        routes: [
          GoRoute(
            path: AppRoutes.addPlant,
            builder: (context, state) =>
                AddPlantWizardScreen(controller: controller),
          ),
          GoRoute(
            path: AppRoutes.garden,
            builder: (context, state) =>
                const Scaffold(body: Text('Garden Screen')),
          ),
        ],
      );
      return MaterialApp.router(
        theme: BotanicalTheme.light,
        routerConfig: router,
      );
    }

    testWidgets('shows step 1 instructions and enables Continue on link', (
      tester,
    ) async {
      final controller = AddPlantWizardController(
        provisioningClient: _sensor(),
        plantRepository: plants,
        localUserId: 'usr_1a2b3c4d',
      );
      _usePhoneSurface(tester);
      await tester.pumpWidget(wrap(controller));

      expect(find.text('Step 1 of 3'), findsOneWidget);
      expect(find.text('Sensor Hardware Sync'), findsWidgets);
      expect(find.text('HOLD [CAL]'), findsOneWidget);
      expect(find.text('PRESS [TRG]'), findsOneWidget);

      final continueButton = find.byKey(
        const Key('wizard_continue_network_button'),
      );
      expect(tester.widget<FilledButton>(continueButton).onPressed, isNull);

      await tester.runAsync(controller.checkSensorLink);
      await tester.pump();
      expect(find.text('Hotspot link active'), findsOneWidget);
      expect(tester.widget<FilledButton>(continueButton).onPressed, isNotNull);

      await _tapVisible(tester, continueButton);
      await tester.pumpAndSettle();
      expect(controller.step, WizardStep.network);
      expect(find.text('Step 2 of 3'), findsOneWidget);
      expect(find.byKey(const Key('wizard_ssid_field')), findsOneWidget);
      expect(find.byKey(const Key('wizard_progress_bar')), findsOneWidget);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        closeTo(2 / 3, 0.01),
      );
      expect(find.byType(SizeTransition), findsWidgets);
    });

    testWidgets('skip, pick species, name and save returns to garden', (
      tester,
    ) async {
      final controller = AddPlantWizardController(
        provisioningClient: _sensor(),
        plantRepository: plants,
        localUserId: 'usr_1a2b3c4d',
      );
      _usePhoneSurface(tester);
      await tester.pumpWidget(wrap(controller));

      final skip = find.byKey(const Key('wizard_skip_provisioning_button'));
      await _tapVisible(tester, skip);
      await tester.pumpAndSettle();
      expect(controller.step, WizardStep.plantProfile);
      expect(find.text('Step 3 of 3'), findsOneWidget);
      expect(
        find.byKey(const Key('wizard_species_search_field')),
        findsOneWidget,
      );

      await tester.runAsync(() => controller.searchSpecies('monstera'));
      await tester.pump();
      final hit = find.byKey(const Key('wizard_species_monstera deliciosa'));
      await _tapVisible(tester, hit);
      expect(find.text('OPENPLANTBOOK VERIFIED'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('wizard_nickname_field')),
        'Living Room Monstera',
      );
      final office = find.byKey(const Key('wizard_zone_Office'));
      await _tapVisible(tester, office);

      final save = find.byKey(const Key('wizard_save_button'));
      await tester.ensureVisible(save);
      await tester.pump();
      await tester.runAsync(() async {
        await tester.tap(save);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();

      expect(find.text('Garden Screen'), findsOneWidget);
      final stored = plants.getPlant('usr_1a2b3c4d_s01')!;
      expect(stored.customName, 'Living Room Monstera');
      expect(stored.placementZone, 'Office');
    });

    testWidgets(
      'shows MQTT flow illustration in step 2 and allows one-tap known plant pick without OpenPlantbook credentials',
      (tester) async {
        final offlineRepo = PlantRepository(
          plantBox: HiveStorage.plantProfileBox,
          stateBox: HiveStorage.cachedPlantStateBox,
          openPlantbookClient: OpenPlantbookClient(
            clientId: '',
            clientSecret: '',
          ),
        );
        final controller = AddPlantWizardController(
          provisioningClient: _sensor(),
          plantRepository: offlineRepo,
          localUserId: 'usr_demo',
        );
        _usePhoneSurface(tester);
        await tester.pumpWidget(wrap(controller));

        // Step 1 -> Step 2
        await tester.runAsync(controller.checkSensorLink);
        await tester.pump();
        await _tapVisible(
          tester,
          find.byKey(const Key('wizard_continue_network_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('wizard_mqtt_flow_illustration')),
          findsOneWidget,
        );

        // Step 2 -> Step 3 via skip/provision
        await tester.enterText(
          find.byKey(const Key('wizard_ssid_field')),
          'HomeWiFi',
        );
        await tester.runAsync(
          () => controller.provisionSensor(ssid: 'HomeWiFi', password: 'pw'),
        );
        await tester.pump();
        await _tapVisible(
          tester,
          find.byKey(const Key('wizard_continue_profile_button')),
        );
        await tester.pumpAndSettle();

        // Live search filters the interactive list immediately as user types (#38)
        expect(
          find.byKey(const Key('wizard_popular_species_list')),
          findsOneWidget,
        );
        await tester.enterText(
          find.byKey(const Key('wizard_species_search_field')),
          'pothos',
        );
        await tester.pump();
        final pothosTile = find.byKey(
          const Key('wizard_species_epipremnum aureum'),
        );
        expect(pothosTile, findsOneWidget);
        await tester.ensureVisible(pothosTile);
        await tester.pump();
        await tester.runAsync(() async {
          await tester.tap(pothosTile);
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('wizard_thresholds_preview')),
          findsOneWidget,
        );

        final save = find.byKey(const Key('wizard_save_button'));
        await tester.ensureVisible(save);
        await tester.pump();
        await tester.runAsync(() async {
          await tester.tap(save);
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await tester.pumpAndSettle();

        final stored = offlineRepo.getPlant('usr_demo_s01')!;
        expect(stored.speciesPid, 'epipremnum aureum');
        expect(stored.minSoilMoist, 20.0);
        expect(stored.maxSoilMoist, 60.0);
        expect(stored.minTemp, 15.0);
        expect(stored.maxTemp, 30.0);
        expect(stored.minEnvHumid, 35.0);
        expect(stored.maxEnvHumid, 80.0);
        expect(stored.minDli, closeTo(3.6, 0.01));
      },
    );
  });

  group('OpenPlantbook threshold evaluators', () {
    const plant = PlantProfile(
      plantEntityId: 'usr_test_s01',
      customName: 'Monstera',
      placementZone: 'Living Room',
      speciesPid: 'monstera deliciosa',
      imageUrl: '',
      avatarStyleId: 0,
      minSoilMoist: 20,
      maxSoilMoist: 60,
      minTemp: 15,
      maxTemp: 30,
      minEnvHumid: 40,
      maxEnvHumid: 80,
      minLightLux: 800,
      maxLightLux: 20000,
      minDli: 5.4,
      maxDli: 19.8,
    );

    CachedPlantState stateWith({
      double moisture = 45,
      double temp = 22,
      double humidity = 55,
      double dli = 10,
    }) => CachedPlantState(
      plantEntityId: 'usr_test_s01',
      lastUpdated: DateTime.utc(2026, 12, 15),
      plantState: 'ok',
      soilMoisture: moisture,
      temperature: temp,
      airHumidity: humidity,
      illuminance: 2000,
      dli: dli,
      vpd: 1.0,
      battery: 90,
      healthScorePercent: 95,
    );

    test('evaluates temperature, humidity, and DLI thresholds', () {
      expect(
        evaluatePlantStatus(plant, stateWith()).severity,
        PlantCareSeverity.healthy,
      );
      expect(
        evaluatePlantStatus(plant, stateWith(temp: 10)).badgeLabel,
        contains('Too Cold'),
      );
      expect(
        evaluatePlantStatus(plant, stateWith(humidity: 25)).badgeLabel,
        contains('Dry Air'),
      );
      expect(
        evaluatePlantStatus(plant, stateWith(dli: 1.5)).badgeLabel,
        contains('Low Light'),
      );

      final humidityInsight = buildConditionInsight(
        plant: plant,
        state: stateWith(humidity: 25),
        streaks: null,
      );
      expect(humidityInsight.isWarning, isTrue);
      expect(humidityInsight.title, 'Low Air Humidity');

      final lightInsight = buildConditionInsight(
        plant: plant,
        state: stateWith(dli: 1.5),
        streaks: null,
      );
      expect(lightInsight.isWarning, isTrue);
      expect(lightInsight.title, 'Insufficient Daily Light');
    });
  });
}
