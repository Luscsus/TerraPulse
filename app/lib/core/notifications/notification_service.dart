import 'dart:async';

import 'package:hive_ce/hive_ce.dart';

import '../../data/local/cached_plant_state_box.dart';
import '../../data/local/notification_preferences_box.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/plant_repository.dart';
import 'local_notifier.dart';

/// Sends the notifications configured in Settings (Issue #16):
///
/// * **Watering Reminders** when soil moisture drops below the plant's
///   OpenPlantbook minimum,
/// * **Low Sensor Battery Alerts** when a sensor battery drops under
///   [lowBatteryPercent],
/// * **Daily Streak Notifications** once a day.
///
/// Readings are checked whenever fresh telemetry lands in
/// `CachedPlantStateBox`. Each alert is sent once per drop and re-armed when
/// the value recovers.
class NotificationService {
  NotificationService({
    required this._preferences,
    required this._authRepository,
    required this._plantRepository,
    required this._stateBox,
    required this._notifier,
  });

  /// Battery level that triggers a low battery alert (`battery < 15`).
  static const double lowBatteryPercent = 15;

  static const int dailyStreakNotificationId = 1;

  final NotificationPreferencesBox _preferences;
  final AuthRepository _authRepository;
  final PlantRepository _plantRepository;
  final CachedPlantStateBox _stateBox;
  final LocalNotifier _notifier;
  StreamSubscription<BoxEvent>? _subscription;

  /// Initializes the plugin, starts watching telemetry and schedules the
  /// daily streak reminder if it is enabled.
  Future<void> start() async {
    await _notifier.initialize();
    _subscription ??= _stateBox.watch().listen((event) {
      final value = event.value;
      if (value is CachedPlantState) {
        unawaited(evaluate(value));
      }
    });
    await _syncDailyStreakReminder();
  }

  bool isEnabled(NotificationKind kind) => _preferences.isEnabled(kind);

  /// Switches [kind] on or off. Turning a kind on asks for the notification
  /// permission first; returns `false` if it was declined.
  Future<bool> setEnabled(NotificationKind kind, bool enabled) async {
    if (enabled && !await _notifier.requestPermission()) {
      return false;
    }
    await _preferences.setEnabled(kind, enabled);
    await _authRepository.setNotificationsEnabled(
      NotificationKind.values.any(_preferences.isEnabled),
    );
    if (kind == NotificationKind.dailyStreak) {
      await _syncDailyStreakReminder();
    }
    return true;
  }

  /// Checks one plant's latest reading against its thresholds.
  Future<void> evaluate(CachedPlantState state) async {
    final plant = _plantRepository.getPlant(state.plantEntityId);
    if (plant == null) {
      return;
    }

    await _check(
      kind: NotificationKind.wateringReminders,
      state: state,
      isLow: plant.minSoilMoist > 0 && state.soilMoisture < plant.minSoilMoist,
      title: '${plant.customName} needs water',
      body:
          'Soil moisture is ${state.soilMoisture.round()}%, below the '
          'optimal ${plant.minSoilMoist.round()}%.',
    );
    await _check(
      kind: NotificationKind.lowBattery,
      state: state,
      isLow: state.battery > 0 && state.battery < lowBatteryPercent,
      title: 'Low sensor battery',
      body:
          'The sensor in ${plant.customName} is at '
          '${state.battery.round()}%. Recharge it soon.',
    );
  }

  Future<void> _check({
    required NotificationKind kind,
    required CachedPlantState state,
    required bool isLow,
    required String title,
    required String body,
  }) async {
    final id = state.plantEntityId;
    final alerted = _preferences.wasAlerted(kind, id);
    if (!isLow) {
      if (alerted) {
        await _preferences.setAlerted(kind, id, false);
      }
      return;
    }
    if (alerted || !_preferences.isEnabled(kind)) {
      return;
    }
    await _notifier.show(
      id: notificationId(kind, id),
      title: title,
      body: body,
    );
    await _preferences.setAlerted(kind, id, true);
  }

  Future<void> _syncDailyStreakReminder() async {
    await _notifier.cancel(dailyStreakNotificationId);
    if (_preferences.isEnabled(NotificationKind.dailyStreak)) {
      await _notifier.showDaily(
        id: dailyStreakNotificationId,
        title: 'Keep your garden streak going',
        body: 'Check on your plants today to keep them in the optimal zone.',
      );
    }
  }

  /// Stable notification id per plant and kind (FNV-1a), above the ids
  /// reserved for scheduled notifications.
  static int notificationId(NotificationKind kind, String plantEntityId) {
    var hash = 0x811c9dc5;
    for (final unit in '${kind.name}:$plantEntityId'.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0x7fffffff;
    }
    return 1000 + hash % 1000000;
  }

  /// Restores default switches and forgets sent alerts (account deletion).
  Future<void> reset() async {
    await _preferences.clear();
    await _syncDailyStreakReminder();
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
  }
}
