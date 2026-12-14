import 'package:hive_ce/hive_ce.dart';

/// Kinds of notifications the user can switch on or off in Settings.
enum NotificationKind { wateringReminders, dailyStreak, lowBattery }

/// Per-kind notification switches and alert bookkeeping.
///
/// `LocalUserProfileBox.notificationsEnabled` stays the master flag (on when
/// any kind is on); this box only stores the individual switches from the
/// Settings screen and which plants were already alerted, so an alert is
/// sent once per drop below the threshold instead of on every refresh.
class NotificationPreferencesBox {
  NotificationPreferencesBox(this._box);

  static const String boxName = 'notification_preferences';

  final Box<bool> _box;

  /// New installs start with every notification enabled.
  bool isEnabled(NotificationKind kind) =>
      _box.get(kind.name, defaultValue: true)!;

  Future<void> setEnabled(NotificationKind kind, bool enabled) =>
      _box.put(kind.name, enabled);

  /// Whether [kind] was already sent for [plantEntityId] and not yet cleared.
  bool wasAlerted(NotificationKind kind, String plantEntityId) =>
      _box.get(_alertKey(kind, plantEntityId), defaultValue: false)!;

  Future<void> setAlerted(
    NotificationKind kind,
    String plantEntityId,
    bool alerted,
  ) => alerted
      ? _box.put(_alertKey(kind, plantEntityId), true)
      : _box.delete(_alertKey(kind, plantEntityId));

  Future<void> clear() => _box.clear();

  static String _alertKey(NotificationKind kind, String plantEntityId) =>
      'alerted.${kind.name}.$plantEntityId';
}
