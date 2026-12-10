import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter_riverpod/flutter_riverpod.dart';

abstract class TestReminders {
  Future<String> replace(DateTime? testDate, {required bool enabled});
}

final notificationsServiceProvider = Provider((ref) => NotificationsService());
final testRemindersProvider = Provider<TestReminders>(
  (ref) => ref.watch(notificationsServiceProvider),
);

abstract class LearningReminders {
  Future<String> scheduleStudy(
    bool enabled,
    int minute, {
    bool requestPermission = true,
  });
}

final learningRemindersProvider = Provider<LearningReminders>(
  (ref) => ref.watch(notificationsServiceProvider),
);

class NotificationsService implements TestReminders, LearningReminders {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  Future<void>? _initializing;
  Future<void> init() => _initializing ??= _init().catchError((Object error) {
    _initializing = null;
    throw error;
  });
  Future<void> _init() async {
    tzdata.initializeTimeZones();
    const ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_test'),
        iOS: ios,
      ),
    );
  }

  @override
  Future<String> scheduleStudy(
    bool enabled,
    int minute, {
    bool requestPermission = true,
  }) async {
    await init();
    await _plugin.cancel(8050);
    if (!enabled) return 'off';
    bool allowed = false;
    if (Platform.isAndroid) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      allowed =
          (requestPermission
              ? await android?.requestNotificationsPermission()
              : await android?.areNotificationsEnabled()) ??
          false;
    } else if (Platform.isIOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      allowed = requestPermission
          ? await ios?.requestPermissions(
                  alert: true,
                  badge: false,
                  sound: true,
                ) ??
                false
          : (await ios?.checkPermissions())?.isEnabled ?? false;
    } else {
      return 'unavailable';
    }
    if (!allowed) return 'blocked';
    final zone = await const MethodChannel(
      'lifeuk/device',
    ).invokeMethod<String>('timeZone');
    if (zone == null) return 'unavailable';
    final location = tz.getLocation(zone);
    final date = nextStudyReminder(DateTime.now(), location, minute);
    await _plugin.zonedSchedule(
      8050,
      'Time for a little UK practice',
      'Continue learning. A few questions today will keep your progress moving.',
      date,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'uk_daily_study',
          'Learning reminders',
          channelDescription: 'Your optional daily study reminder',
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
    return 'scheduled';
  }

  @override
  Future<String> replace(DateTime? testDate, {required bool enabled}) async {
    await init();
    await _plugin.cancel(8041);
    await _plugin.cancel(8042);
    if (!enabled || testDate == null) return 'off';
    final bool allowed;
    if (Platform.isAndroid) {
      allowed =
          await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission() ??
          false;
    } else if (Platform.isIOS) {
      allowed =
          await _plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, badge: false, sound: true) ??
          false;
    } else {
      return 'unavailable';
    }
    if (!allowed) return 'blocked';
    final now = DateTime.now().toUtc();
    final reminders = reminderTimes(testDate, now);
    if (reminders.isEmpty) return 'tooSoon';
    try {
      for (var i = 0; i < reminders.length; i++) {
        await _plugin.zonedSchedule(
          8041 + i,
          'Your Life in the UK test',
          reminders[i].difference(testDate).abs().inHours >= 24
              ? 'Your test is tomorrow. Check your booking details and identification.'
              : 'Your test is in one hour. Check your booking details and travel time.',
          tz.TZDateTime.from(reminders[i], tz.UTC),
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'uk_test_date',
              'Test date reminders',
              channelDescription: 'Reminders for the test date you set',
              importance: Importance.defaultImportance,
            ),
            iOS: DarwinNotificationDetails(),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      }
    } catch (_) {
      await _plugin.cancel(8041);
      await _plugin.cancel(8042);
      rethrow;
    }
    return 'scheduled';
  }
}

List<DateTime> reminderTimes(DateTime testDate, DateTime now) => [
  testDate.toUtc().subtract(const Duration(days: 1)),
  testDate.toUtc().subtract(const Duration(hours: 1)),
].where((time) => time.isAfter(now.toUtc())).toList();

tz.TZDateTime nextStudyReminder(
  DateTime now,
  tz.Location location,
  int minute,
) {
  if (minute < 0 || minute >= 1440) throw ArgumentError.value(minute);
  final local = tz.TZDateTime.from(now, location);
  var next = tz.TZDateTime(
    location,
    local.year,
    local.month,
    local.day,
    minute ~/ 60,
    minute % 60,
  );
  if (!next.isAfter(local)) {
    next = tz.TZDateTime(
      location,
      local.year,
      local.month,
      local.day + 1,
      minute ~/ 60,
      minute % 60,
    );
  }
  return next;
}
