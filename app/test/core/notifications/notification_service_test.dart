import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:terrapulse_app/core/network/open_plantbook_client.dart';
import 'package:terrapulse_app/core/notifications/notification_service.dart';
import 'package:terrapulse_app/data/local/cached_plant_state_box.dart';
import 'package:terrapulse_app/data/local/hive_storage.dart';
import 'package:terrapulse_app/data/local/notification_preferences_box.dart';
import 'package:terrapulse_app/data/repositories/auth_repository.dart';
import 'package:terrapulse_app/data/repositories/plant_repository.dart';

import '../../support/fakes.dart';

CachedPlantState _state({double moisture = 50, double battery = 90}) =>
    CachedPlantState(
      plantEntityId: 'usr_1a2b3c4d_s01',
      lastUpdated: DateTime.utc(2026, 12, 13),
      plantState: 'ok',
      soilMoisture: moisture,
      temperature: 22,
      airHumidity: 55,
      illuminance: 800,
      dli: 11,
      vpd: 1.1,
      battery: battery,
      healthScorePercent: 95,
    );

void main() {
  late Directory tempDir;
  late RecordingNotifier notifier;
  late AuthRepository auth;
  late NotificationService service;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('terrapulse_notify_');
    Hive.init(tempDir.path);
    await HiveStorage.openBoxes();
    notifier = RecordingNotifier();
    auth = AuthRepository(profileBox: HiveStorage.localUserProfileBox);
    await auth.ensureLocalProfile();
    final plants = PlantRepository(
      plantBox: HiveStorage.plantProfileBox,
      stateBox: HiveStorage.cachedPlantStateBox,
      openPlantbookClient: OpenPlantbookClient(),
    );
    await plants.savePlantProfile(testPlant());
    service = NotificationService(
      preferences: HiveStorage.notificationPreferencesBox,
      authRepository: auth,
      plantRepository: plants,
      stateBox: HiveStorage.cachedPlantStateBox,
      notifier: notifier,
    );
  });

  tearDown(() async {
    await service.dispose();
    await HiveStorage.close();
    await tempDir.delete(recursive: true);
  });

  test('watering reminder is sent once per drop below the minimum', () async {
    await service.evaluate(_state(moisture: 30));
    await service.evaluate(_state(moisture: 28));
    expect(notifier.shown, ['Living Room Monstera needs water']);

    await service.evaluate(_state(moisture: 45));
    await service.evaluate(_state(moisture: 20));
    expect(notifier.shown, hasLength(2));
  });

  test('low battery alert fires under 15% and respects its switch', () async {
    await service.setEnabled(NotificationKind.lowBattery, false);
    await service.evaluate(_state(battery: 12));
    expect(notifier.shown, isEmpty);

    await service.evaluate(_state(battery: 80));
    await service.setEnabled(NotificationKind.lowBattery, true);
    await service.evaluate(_state(battery: 14));
    expect(notifier.shown, ['Low sensor battery']);
  });

  test('new telemetry in the cache is checked automatically', () async {
    await service.start();
    await HiveStorage.cachedPlantStateBox.put(_state(moisture: 10));
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(notifier.shown, ['Living Room Monstera needs water']);
  });

  test('daily streak reminder follows its switch and master flag', () async {
    await service.start();
    expect(notifier.daily, {NotificationService.dailyStreakNotificationId});

    await service.setEnabled(NotificationKind.dailyStreak, false);
    expect(notifier.daily, isEmpty);
    expect(auth.currentProfile!.notificationsEnabled, isTrue);

    await service.setEnabled(NotificationKind.wateringReminders, false);
    await service.setEnabled(NotificationKind.lowBattery, false);
    expect(auth.currentProfile!.notificationsEnabled, isFalse);
  });

  test('declined permission keeps the switch off', () async {
    await service.setEnabled(NotificationKind.wateringReminders, false);
    notifier.permissionGranted = false;

    final ok = await service.setEnabled(
      NotificationKind.wateringReminders,
      true,
    );

    expect(ok, isFalse);
    expect(service.isEnabled(NotificationKind.wateringReminders), isFalse);
  });

  test('notification ids are stable and distinct per kind', () {
    final water = NotificationService.notificationId(
      NotificationKind.wateringReminders,
      'usr_1a2b3c4d_s01',
    );
    expect(
      NotificationService.notificationId(
        NotificationKind.wateringReminders,
        'usr_1a2b3c4d_s01',
      ),
      water,
    );
    expect(
      NotificationService.notificationId(
        NotificationKind.lowBattery,
        'usr_1a2b3c4d_s01',
      ),
      isNot(water),
    );
    expect(water, greaterThanOrEqualTo(1000));
  });
}
