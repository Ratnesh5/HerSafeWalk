import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);
    await _plugin.initialize(initSettings);
    _initialized = true;
  }

  Future<void> showSosAlert({
    required String title,
    required String body,
  }) async {
    await init();
    const androidDetails = AndroidNotificationDetails(
      'hersafewalk_sos',
      'SOS Emergency Alerts',
      channelDescription: 'Critical SOS emergency notifications',
      importance: Importance.max,
      priority: Priority.max,
      enableVibration: true,
      playSound: true,
    );
    await _plugin.show(
      1001,
      title,
      body,
      const NotificationDetails(android: androidDetails),
    );
  }

  Future<void> showWalkReminder({
    required String title,
    required String body,
  }) async {
    await init();
    const androidDetails = AndroidNotificationDetails(
      'hersafewalk_walk',
      'Safe Walk Tracking',
      channelDescription: 'Real-time Safe Walk status and timer alerts',
      importance: Importance.high,
      priority: Priority.high,
    );
    await _plugin.show(
      1002,
      title,
      body,
      const NotificationDetails(android: androidDetails),
    );
  }
}
