import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Local notification service for rest timer and reminders.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();
  factory NotificationService() => instance;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const restChannelId = 'rest_timer';
  static const reminderChannelId = 'morning_reminder';

  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;

    tz_data.initializeTimeZones();

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    await _plugin.initialize(
      const InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      ),
    );

    const restChannel = AndroidNotificationChannel(
      restChannelId,
      'Odpočinek',
      description: 'Notifikace po uplynutí pauzy mezi sériemi',
      importance: Importance.high,
    );

    const reminderChannel = AndroidNotificationChannel(
      reminderChannelId,
      'Připomínka',
      description: 'Připomínka na trénink',
      importance: Importance.defaultImportance,
    );

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(restChannel);
    await android?.createNotificationChannel(reminderChannel);

    _initialized = true;
  }

  Future<bool> requestPermissions() async {
    if (kIsWeb) return false;
    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    final granted = await ios?.requestPermissions(
      alert: true,
      badge: true,
      sound: true,
    );
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.requestNotificationsPermission();
    return granted ?? true;
  }

  Future<void> showRestTimerComplete() async {
    if (kIsWeb || !_initialized) return;
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        restChannelId,
        'Odpočinek',
        channelDescription: 'Notifikace po uplynutí pauzy',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );

    await _plugin.show(
      1,
      'Pauza skončila!',
      'Je čas na další sérii.',
      details,
    );
  }

  Future<void> scheduleMorningReminder({
    required String time,
    required bool enabled,
  }) async {
    if (kIsWeb || !_initialized) return;
    await _plugin.cancel(2);
    if (!enabled) return;

    final parts = time.split(':');
    final hour = int.tryParse(parts[0]) ?? 7;
    final minute = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;

    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        reminderChannelId,
        'Připomínka',
        channelDescription: 'Připomínka na trénink',
      ),
      iOS: DarwinNotificationDetails(),
    );

    await _plugin.zonedSchedule(
      2,
      'Čas na trénink!',
      'Naplánuj si dnešní trénink v GymLog.',
      scheduled,
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }
}
