import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as data;
import 'package:timezone/timezone.dart' as tz;
import 'package:exampro/core/notifications/notifications.dart';
import 'package:exampro/core/preferences/app_preferences.dart';
import 'package:exampro/features/study_reminders/study_reminder_card.dart';
import 'offline_practice_test.dart' show MemoryStorage;

class FakeLearningReminders implements LearningReminders {
  final calls = <(bool, int, bool)>[];
  String status = 'scheduled';
  @override
  Future<String> scheduleStudy(
    bool enabled,
    int minute, {
    bool requestPermission = true,
  }) async {
    calls.add((enabled, minute, requestPermission));
    return enabled ? status : 'off';
  }
}

void main() {
  test(
    'daily wall-clock reminder crosses UK daylight-saving changes correctly',
    () {
      data.initializeTimeZones();
      final london = tz.getLocation('Europe/London');
      final next = nextStudyReminder(
        DateTime.utc(2026, 3, 28, 21),
        london,
        19 * 60,
      );
      expect(next.hour, 19);
      expect(next.day, 29);
      expect(next.toUtc().hour, 18);
      final winter = nextStudyReminder(
        DateTime.utc(2026, 10, 24, 21),
        london,
        19 * 60,
      );
      expect(winter.day, 25);
      expect(winter.toUtc().hour, 19);
    },
  );
  test(
    'reminder preference survives restart, restore does not prompt, and disabling cancels',
    () async {
      final storage = MemoryStorage();
      final prefs = AppPreferencesController(storage);
      await prefs.ready;
      final notifications = FakeLearningReminders();
      final service = StudyReminderService(prefs, notifications);
      await service.save(true, 500);
      expect(prefs.value.studyReminders, true);
      expect(prefs.value.studyMinute, 500);
      expect(prefs.value.studyReminderStatus, 'scheduled');
      final restored = AppPreferencesController(storage);
      await restored.ready;
      final service2 = StudyReminderService(restored, notifications);
      await service2.restore();
      expect(notifications.calls.last, (true, 500, false));
      await service2.save(false, 500);
      await service2.restore();
      expect(notifications.calls.last, (false, 500, true));
      expect(restored.value.studyReminders, false);
      expect(restored.value.studyReminderStatus, 'off');
      restored.dispose();
      prefs.dispose();
    },
  );
  test(
    'denied notification permission is visible and old preferences migrate with reminders off',
    () async {
      final prefs = AppPreferencesController(MemoryStorage());
      await prefs.ready;
      expect(prefs.value.studyReminders, false);
      final fake = FakeLearningReminders()..status = 'blocked';
      await StudyReminderService(prefs, fake).save(true, 1140);
      expect(prefs.value.studyReminderStatus, 'blocked');
      expect(prefs.value.testDate, isNull);
      prefs.dispose();
    },
  );
}
