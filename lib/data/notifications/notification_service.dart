import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// One scheduled weekday reminder slot.
class RoutineReminder {
  final int hour;
  final int minute;
  final String title;
  final String body;

  const RoutineReminder({
    required this.hour,
    required this.minute,
    required this.title,
    required this.body,
  });
}

/// Schedules local weekday routine reminders on Android & iOS (100% free, no server needed).
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const List<RoutineReminder> weekdaySchedule = [
    RoutineReminder(
      hour: 14,
      minute: 30,
      title: 'Midday Check-in 🌿',
      body:
          'Hope lunch was great! Tap Quick Log to record your meals so far.',
    ),
    RoutineReminder(
      hour: 23,
      minute: 30,
      title: 'Night Check-in 🌙',
      body:
          'Before you sleep, tap Quick Log to log dinner, workout, sleep & lifestyle.',
    ),
  ];

  static const AndroidNotificationDetails _androidDetails =
      AndroidNotificationDetails(
    'pcos_daily_routine',
    'Daily Routine Reminders',
    channelDescription: 'Weekday meal, workout, and lifestyle check-in reminders',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
  );

  static const NotificationDetails _notificationDetails = NotificationDetails(
    android: _androidDetails,
    iOS: DarwinNotificationDetails(),
  );

  Future<void> init() async {
    if (kIsWeb || _initialized) return;

    tz.initializeTimeZones();
    _setLocalTimezone();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings();
    await _plugin.initialize(
      const InitializationSettings(android: androidInit, iOS: iosInit),
    );

    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _plugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission();
      } catch (_) {}
    }

    _initialized = true;
  }

  void _setLocalTimezone() {
    try {
      final offset = DateTime.now().timeZoneOffset;
      // Match India (+05:30) directly, otherwise pick first matching offset location.
      if (offset.inMinutes == 330) {
        tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
        return;
      }
      for (final name in tz.timeZoneDatabase.locations.keys) {
        final loc = tz.getLocation(name);
        if (loc.currentTimeZone.offset == offset.inMilliseconds) {
          tz.setLocalLocation(loc);
          return;
        }
      }
    } catch (_) {
      // Fallback safely to tz.local default.
    }
  }

  /// Schedules the 2 gentle reminders (after lunch & before sleep) for Monday through Friday.
  Future<void> scheduleWeekdayRoutine() async {
    if (kIsWeb) return;
    await init();
    await _plugin.cancelAll();

    const weekdays = [
      DateTime.monday,
      DateTime.tuesday,
      DateTime.wednesday,
      DateTime.thursday,
      DateTime.friday,
    ];

    var id = 100;
    for (final slot in weekdaySchedule) {
      for (final weekday in weekdays) {
        final scheduled = _nextInstanceOfWeekdayTime(
          weekday: weekday,
          hour: slot.hour,
          minute: slot.minute,
        );
        await _plugin.zonedSchedule(
          id++,
          slot.title,
          slot.body,
          scheduled,
          _notificationDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        );
      }
    }
  }

  tz.TZDateTime _nextInstanceOfWeekdayTime({
    required int weekday,
    required int hour,
    required int minute,
  }) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled =
        tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    while (scheduled.weekday != weekday || !scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  /// Cancels all scheduled reminders.
  Future<void> cancelAll() async {
    if (kIsWeb) return;
    await init();
    await _plugin.cancelAll();
  }

  /// Fires an immediate test notification so she can verify it works on her phone.
  Future<void> sendTestNotification() async {
    if (kIsWeb) return;
    await init();
    await _plugin.show(
      999,
      'PCOS Companion 🌸',
      'Your weekday routine reminders are active!',
      _notificationDetails,
    );
  }
}
