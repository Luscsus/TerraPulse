import 'package:hive_ce_flutter/hive_flutter.dart';

import 'cached_plant_state_box.dart';
import 'local_user_profile_box.dart';
import 'notification_preferences_box.dart';
import 'plant_profile_box.dart';

/// Initializes Hive, registers TerraPulse type adapters and opens the three
/// offline-first boxes (`LocalUserProfileBox`, `PlantProfileBox`,
/// `CachedPlantStateBox`) plus the notification switches from Settings.
abstract final class HiveStorage {
  static bool _isOpen = false;

  /// Call once in `main()` before `runApp`.
  static Future<void> init() async {
    if (_isOpen) {
      return;
    }
    await Hive.initFlutter();
    await openBoxes();
  }

  /// Registers adapters and opens boxes. Tests call this after `Hive.init`
  /// with a temporary directory instead of [init].
  static Future<void> openBoxes() async {
    registerAdapters();
    await Future.wait([
      Hive.openBox<LocalUserProfile>(LocalUserProfileBox.boxName),
      Hive.openBox<PlantProfile>(PlantProfileBox.boxName),
      Hive.openBox<CachedPlantState>(CachedPlantStateBox.boxName),
      Hive.openBox<bool>(NotificationPreferencesBox.boxName),
    ]);
    _isOpen = true;
  }

  /// Registers all TerraPulse adapters (safe to call more than once).
  static void registerAdapters() {
    final profileAdapter = LocalUserProfileAdapter();
    if (!Hive.isAdapterRegistered(profileAdapter.typeId)) {
      Hive.registerAdapter(profileAdapter);
    }
    final plantAdapter = PlantProfileAdapter();
    if (!Hive.isAdapterRegistered(plantAdapter.typeId)) {
      Hive.registerAdapter(plantAdapter);
    }
    final stateAdapter = CachedPlantStateAdapter();
    if (!Hive.isAdapterRegistered(stateAdapter.typeId)) {
      Hive.registerAdapter(stateAdapter);
    }
  }

  static LocalUserProfileBox get localUserProfileBox => LocalUserProfileBox(
    Hive.box<LocalUserProfile>(LocalUserProfileBox.boxName),
  );

  static PlantProfileBox get plantProfileBox =>
      PlantProfileBox(Hive.box<PlantProfile>(PlantProfileBox.boxName));

  static CachedPlantStateBox get cachedPlantStateBox => CachedPlantStateBox(
    Hive.box<CachedPlantState>(CachedPlantStateBox.boxName),
  );

  static NotificationPreferencesBox get notificationPreferencesBox =>
      NotificationPreferencesBox(
        Hive.box<bool>(NotificationPreferencesBox.boxName),
      );

  /// Closes all boxes (used by tests and on account deletion).
  static Future<void> close() async {
    await Hive.close();
    _isOpen = false;
  }
}
