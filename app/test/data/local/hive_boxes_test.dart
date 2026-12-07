import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:terrapulse_app/data/local/cached_plant_state_box.dart';
import 'package:terrapulse_app/data/local/hive_storage.dart';
import 'package:terrapulse_app/data/local/local_user_profile_box.dart';
import 'package:terrapulse_app/data/local/plant_profile_box.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('terrapulse_hive_');
    Hive.init(tempDir.path);
    await HiveStorage.openBoxes();
  });

  tearDown(() async {
    await HiveStorage.close();
    await tempDir.delete(recursive: true);
  });

  /// Closes and reopens all boxes so values are read back from disk.
  Future<void> reopen() async {
    await HiveStorage.close();
    Hive.init(tempDir.path);
    await HiveStorage.openBoxes();
  }

  test('LocalUserProfileBox persists the profile', () async {
    final evaluated = DateTime(2026, 12, 7, 8, 30);
    await HiveStorage.localUserProfileBox.save(
      LocalUserProfile(
        localUserId: 'usr_1a2b3c4d',
        firebaseUid: 'firebase-uid',
        displayName: 'Matija',
        currentGardenStreak: 3,
        longestGardenStreak: 7,
        lastStreakEvaluationDate: evaluated,
        notificationsEnabled: false,
        isCloudSynced: true,
      ),
    );

    await reopen();
    final profile = HiveStorage.localUserProfileBox.read()!;

    expect(profile.localUserId, 'usr_1a2b3c4d');
    expect(profile.firebaseUid, 'firebase-uid');
    expect(profile.displayName, 'Matija');
    expect(profile.currentGardenStreak, 3);
    expect(profile.longestGardenStreak, 7);
    expect(profile.lastStreakEvaluationDate, evaluated);
    expect(profile.notificationsEnabled, isFalse);
    expect(profile.isCloudSynced, isTrue);
  });

  test('PlantProfileBox stores plants keyed by plantEntityId', () async {
    const plant = PlantProfile(
      plantEntityId: 'usr_1a2b_s01',
      customName: 'Living Room Monstera',
      placementZone: 'Living Room',
      speciesPid: 'monstera deliciosa',
      imageUrl: 'https://opb-img.plantbook.io/monstera%20deliciosa.jpg',
      avatarStyleId: 2,
      minSoilMoist: 15,
      maxSoilMoist: 60,
      minTemp: 12,
      maxTemp: 32,
      minEnvHumid: 30,
      maxEnvHumid: 80,
      minLightLux: 1500,
      maxLightLux: 30000,
      minDli: 9,
      maxDli: 25.92,
    );
    await HiveStorage.plantProfileBox.put(plant);

    await reopen();
    final box = HiveStorage.plantProfileBox;
    final stored = box.get('usr_1a2b_s01')!;

    expect(box.getAll(), hasLength(1));
    expect(stored.customName, 'Living Room Monstera');
    expect(stored.placementZone, 'Living Room');
    expect(stored.avatarStyleId, 2);
    expect(stored.minSoilMoist, 15.0);
    expect(stored.maxDli, 25.92);

    await box.delete('usr_1a2b_s01');
    expect(box.isEmpty, isTrue);
  });

  test('CachedPlantStateBox persists the last state', () async {
    final updated = DateTime.utc(2026, 12, 7, 10);
    await HiveStorage.cachedPlantStateBox.put(
      CachedPlantState(
        plantEntityId: 'zlati_potos',
        lastUpdated: updated,
        plantState: 'ok',
        soilMoisture: 42.5,
        temperature: 23.1,
        airHumidity: 58,
        illuminance: 850,
        dli: 12.4,
        vpd: 1.18,
        battery: 95,
        healthScorePercent: 98,
      ),
    );

    await reopen();
    final state = HiveStorage.cachedPlantStateBox.get('zlati_potos')!;

    expect(state.lastUpdated.isAtSameMomentAs(updated), isTrue);
    expect(state.plantState, 'ok');
    expect(state.soilMoisture, 42.5);
    expect(state.vpd, 1.18);
    expect(state.healthScorePercent, 98);
  });
}
