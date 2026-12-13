import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Shows device notifications. Implemented by [FlutterLocalNotifier]; tests
/// use a recording fake.
abstract interface class LocalNotifier {
  Future<void> initialize();

  /// Asks for the Android 13+ notification permission. Returns `false` when
  /// the user declines.
  Future<bool> requestPermission();

  Future<void> show({
    required int id,
    required String title,
    required String body,
  });

  /// Repeats a notification once a day until [cancel] is called.
  Future<void> showDaily({
    required int id,
    required String title,
    required String body,
  });

  Future<void> cancel(int id);
}

/// [LocalNotifier] backed by `flutter_local_notifications`.
class FlutterLocalNotifier implements LocalNotifier {
  FlutterLocalNotifier([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'terrapulse_plant_alerts',
      'Plant alerts',
      channelDescription:
          'Watering reminders, streak reminders and low sensor battery alerts.',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  @override
  Future<void> initialize() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
  }

  @override
  Future<bool> requestPermission() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? true;
  }

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
  }) => _plugin.show(
    id: id,
    title: title,
    body: body,
    notificationDetails: _details,
  );

  @override
  Future<void> showDaily({
    required int id,
    required String title,
    required String body,
  }) => _plugin.periodicallyShow(
    id: id,
    title: title,
    body: body,
    repeatInterval: RepeatInterval.daily,
    notificationDetails: _details,
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
  );

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);
}
