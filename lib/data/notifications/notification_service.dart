import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// One scheduled daily routine reminder slot.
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

/// Schedules local daily routine reminders on Android & iOS (100% free, no server needed).
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const String _enabledPrefsKey = 'notifications_enabled_v1';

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
    'pcos_daily_routine_v2',
    'Daily Routine Reminders',
    channelDescription: 'Daily meal, workout, and lifestyle check-in reminders',
    importance: Importance.high,
    priority: Priority.high,
  );

  static const NotificationDetails _notificationDetails = NotificationDetails(
    android: _androidDetails,
    iOS: DarwinNotificationDetails(),
  );

  Future<bool> isEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_enabledPrefsKey) ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<void> setEnabled(bool enabled) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_enabledPrefsKey, enabled);
    } catch (_) {}
    if (enabled) {
      await scheduleWeekdayRoutine(requestExactIfNeeded: true);
    } else {
      await cancelAll();
    }
  }

  Future<void> init({bool requestPermissions = true}) async {
    if (kIsWeb || _initialized) return;

    tz.initializeTimeZones();
    _setLocalTimezone();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings();
    await _plugin.initialize(
      const InitializationSettings(android: androidInit, iOS: iosInit),
    );

    if (requestPermissions && defaultTargetPlatform == TargetPlatform.android) {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      try {
        await androidImpl?.requestNotificationsPermission();
      } catch (_) {}
    }

    _initialized = true;
  }

  void _setLocalTimezone() {
    try {
      final offset = DateTime.now().timeZoneOffset;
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

  /// Schedules reminders on startup only when enabled in preferences.
  Future<void> scheduleIfEnabled() async {
    if (kIsWeb) return;
    if (await isEnabled()) {
      await scheduleWeekdayRoutine();
    }
  }

  Future<AndroidScheduleMode> _resolveAndroidScheduleMode({
    bool requestExactIfNeeded = false,
  }) async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return AndroidScheduleMode.inexactAllowWhileIdle;
    }
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidImpl == null) {
      return AndroidScheduleMode.inexactAllowWhileIdle;
    }
    try {
      var canExact = await androidImpl.canScheduleExactNotifications() ?? false;
      if (!canExact && requestExactIfNeeded) {
        await androidImpl.requestExactAlarmsPermission();
        canExact = await androidImpl.canScheduleExactNotifications() ?? false;
      }
      if (canExact) {
        return AndroidScheduleMode.exactAllowWhileIdle;
      }
    } catch (_) {}
    return AndroidScheduleMode.inexactAllowWhileIdle;
  }

  /// Schedules daily check-in reminders (2:30 PM & 11:30 PM).
  Future<void> scheduleWeekdayRoutine({bool requestExactIfNeeded = false}) async {
    if (kIsWeb) return;
    await init();
    await _plugin.cancelAll();

    final scheduleMode = await _resolveAndroidScheduleMode(
      requestExactIfNeeded: requestExactIfNeeded,
    );

    var id = 100;
    for (final slot in weekdaySchedule) {
      final scheduled = _nextInstanceOfTime(
        hour: slot.hour,
        minute: slot.minute,
      );
      await _plugin.zonedSchedule(
        id++,
        slot.title,
        slot.body,
        scheduled,
        _notificationDetails,
        androidScheduleMode: scheduleMode,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }

  tz.TZDateTime _nextInstanceOfTime({
    required int hour,
    required int minute,
  }) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled =
        tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (!scheduled.isAfter(now)) {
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

  /// Fires an immediate test notification and returns a user-facing status note.
  Future<String> sendTestNotification() async {
    if (kIsWeb) {
      return 'Local reminders are supported on Android & iOS.';
    }
    await init();

    var notificationsAllowed = true;
    var exactAllowed = true;
    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidImpl != null) {
        notificationsAllowed =
            await androidImpl.areNotificationsEnabled() ?? true;
        if (!notificationsAllowed) {
          notificationsAllowed =
              await androidImpl.requestNotificationsPermission() ?? false;
        }
        exactAllowed =
            await androidImpl.canScheduleExactNotifications() ?? false;
        if (!exactAllowed) {
          await androidImpl.requestExactAlarmsPermission();
          exactAllowed =
              await androidImpl.canScheduleExactNotifications() ?? false;
        }
      }
    }

    if (!notificationsAllowed) {
      return 'Notification permission is blocked in Android Settings.';
    }

    await scheduleIfEnabled();
    await _plugin.show(
      999,
      'PCOS Companion 🌸',
      'Your daily routine reminders are active!',
      _notificationDetails,
    );

    return exactAllowed
        ? 'Test notification sent! Exact daily reminders active.'
        : 'Test notification sent! Allow "Alarms & reminders" in Android Settings for exact timing.';
  }
}
