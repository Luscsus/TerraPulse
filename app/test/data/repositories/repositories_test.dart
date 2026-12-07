import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:terrapulse_app/core/network/api_exception.dart';
import 'package:terrapulse_app/core/network/open_plantbook_client.dart';
import 'package:terrapulse_app/core/network/terrapulse_api_client.dart';
import 'package:terrapulse_app/data/local/cached_plant_state_box.dart';
import 'package:terrapulse_app/data/local/hive_storage.dart';
import 'package:terrapulse_app/data/repositories/auth_repository.dart';
import 'package:terrapulse_app/data/repositories/plant_repository.dart';
import 'package:terrapulse_app/data/repositories/telemetry_repository.dart';

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('terrapulse_repo_');
    Hive.init(tempDir.path);
    await HiveStorage.openBoxes();
  });

  tearDown(() async {
    await HiveStorage.close();
    await tempDir.delete(recursive: true);
  });

  group('AuthRepository', () {
    test('creates the local profile once and reuses it', () async {
      final now = DateTime(2026, 12, 7);
      final repository = AuthRepository(
        profileBox: HiveStorage.localUserProfileBox,
        clock: () => now,
        random: Random(1),
      );

      final first = await repository.ensureLocalProfile();
      final second = await repository.ensureLocalProfile();

      expect(first.localUserId, matches(RegExp(r'^usr_[0-9a-f]{8}$')));
      expect(second.localUserId, first.localUserId);
      expect(first.displayName, AuthRepository.defaultDisplayName);
      expect(first.lastStreakEvaluationDate, now);
      expect(first.firebaseUid, isNull);
    });

    test('garden streak keeps the longest value', () async {
      final repository = AuthRepository(
        profileBox: HiveStorage.localUserProfileBox,
      );

      await repository.updateGardenStreak(
        currentStreak: 5,
        evaluatedAt: DateTime(2026, 12, 6),
      );
      final profile = await repository.updateGardenStreak(
        currentStreak: 0,
        evaluatedAt: DateTime(2026, 12, 7),
      );

      expect(profile.currentGardenStreak, 0);
      expect(profile.longestGardenStreak, 5);
      expect(profile.lastStreakEvaluationDate, DateTime(2026, 12, 7));
    });
  });

  group('PlantRepository', () {
    test('savePlant stores OpenPlantbook thresholds in Hive', () async {
      final openPlantbook = OpenPlantbookClient(
        baseUrl: 'https://opb.example.test/api/v1',
        clientId: 'id',
        clientSecret: 'secret',
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/token/')) {
            return _json({'access_token': 'abc', 'expires_in': 3600});
          }
          return _json({
            'pid': 'monstera deliciosa',
            'display_pid': 'Monstera deliciosa',
            'alias': 'monstera deliciosa',
            'max_light_mmol': 7200,
            'min_light_mmol': 2500,
            'max_light_lux': 30000,
            'min_light_lux': 1500,
            'max_temp': 32,
            'min_temp': 12,
            'max_env_humid': 80,
            'min_env_humid': 30,
            'max_soil_moist': 60,
            'min_soil_moist': 15,
            'image_url': null,
          });
        }),
      );
      final repository = PlantRepository(
        plantBox: HiveStorage.plantProfileBox,
        stateBox: HiveStorage.cachedPlantStateBox,
        openPlantbookClient: openPlantbook,
      );

      final plant = await repository.savePlant(
        plantEntityId: 'usr_1a2b_s01',
        customName: '  ',
        placementZone: 'Living Room',
        speciesPid: 'monstera deliciosa',
      );

      expect(repository.hasPlants, isTrue);
      expect(repository.getPlant('usr_1a2b_s01'), isNotNull);
      expect(plant.customName, 'Monstera deliciosa');
      expect(plant.imageUrl, isEmpty);
      expect(plant.minSoilMoist, 15.0);
      expect(plant.maxLightLux, 30000.0);
      expect(plant.maxDli, closeTo(25.92, 0.001));

      await repository.deletePlant('usr_1a2b_s01');
      expect(repository.getPlants(), isEmpty);
    });
  });

  group('TelemetryRepository', () {
    test('refresh caches readings with backend health scores', () async {
      final api = TerraPulseApiClient(
        baseUrl: 'https://api.example.test',
        httpClient: MockClient((request) async {
          if (request.url.path == '/plants/latest') {
            return _json([
              {
                'plant_entity_id': 'zlati_potos',
                'time': '2026-12-07T10:00:00+00:00',
                'plant_state': 'ok',
                'soil_moisture': 42.5,
                'temperature': 23.1,
                'vapour_pressure_deficit': 1.18,
                'battery': 95,
              },
            ]);
          }
          return _json({
            'plant_entity_id': 'zlati_potos',
            'current_streak': 3,
            'longest_streak': 5,
            'health_score_percent': 97,
            'health_status': 'excellent',
            'healthy_days': 10,
            'total_days_evaluated': 10,
          });
        }),
      );
      final repository = TelemetryRepository(
        apiClient: api,
        stateBox: HiveStorage.cachedPlantStateBox,
      );

      final result = await repository.refreshLatestStates(['zlati_potos']);

      expect(result.isFromCache, isFalse);
      final cached = repository.getCachedState('zlati_potos')!;
      expect(cached.soilMoisture, 42.5);
      expect(cached.vpd, 1.18);
      expect(cached.airHumidity, 0);
      expect(cached.healthScorePercent, 97);
    });

    test('returns cached states when the backend is unreachable', () async {
      await HiveStorage.cachedPlantStateBox.put(
        CachedPlantState(
          plantEntityId: 'zlati_potos',
          lastUpdated: DateTime.utc(2026, 12, 6),
          plantState: 'ok',
          soilMoisture: 40,
          temperature: 22,
          airHumidity: 55,
          illuminance: 800,
          dli: 11,
          vpd: 1.1,
          battery: 96,
          healthScorePercent: 95,
        ),
      );
      final repository = TelemetryRepository(
        apiClient: TerraPulseApiClient(
          baseUrl: 'https://api.example.test',
          httpClient: MockClient(
            (request) async => throw http.ClientException('offline'),
          ),
        ),
        stateBox: HiveStorage.cachedPlantStateBox,
      );

      final result = await repository.refreshLatestStates([
        'zlati_potos',
        'unknown_plant',
      ]);

      expect(result.isFromCache, isTrue);
      expect(result.states.single.soilMoisture, 40.0);
    });

    test('server errors are not hidden by the cache', () async {
      final repository = TelemetryRepository(
        apiClient: TerraPulseApiClient(
          baseUrl: 'https://api.example.test',
          httpClient: MockClient(
            (request) async => _json({'detail': 'boom'}, 500),
          ),
        ),
        stateBox: HiveStorage.cachedPlantStateBox,
      );

      await expectLater(
        repository.refreshLatestStates(['zlati_potos']),
        throwsA(isA<ApiException>()),
      );
    });
  });
}
