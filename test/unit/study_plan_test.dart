import 'package:flutter_test/flutter_test.dart';
import 'package:exampro/core/preferences/app_preferences.dart';
import 'package:exampro/core/notifications/notifications.dart';
import 'package:exampro/core/reviews/review_service.dart';
import 'package:exampro/features/test_date/test_date_service.dart';
import 'offline_practice_test.dart' show MemoryStorage;

class FakeReminders implements TestReminders {
  DateTime? date;
  bool enabled = false;
  String status = 'scheduled';
  bool fail = false;
  @override
  Future<String> replace(DateTime? testDate, {required bool enabled}) async {
    if (fail) throw StateError('Device scheduling failed');
    date = testDate;
    this.enabled = enabled;
    return enabled ? status : 'off';
  }
}

class FakeStore implements StoreReview {
  int requests = 0;
  bool available = true;
  @override
  Future<bool> isAvailable() async => available;
  @override
  Future<void> request() async {
    requests++;
  }
}

void main() {
  test(
    'test date, skip preference and reminder state persist independently of practice',
    () async {
      final storage = MemoryStorage();
      final p = AppPreferencesController(storage);
      await p.ready;
      final reminders = FakeReminders();
      final service = TestDateService(p, reminders);
      final date = DateTime.now().toUtc().add(const Duration(days: 30));
      await service.save(date, true);
      expect(reminders.date, date);
      expect(reminders.enabled, true);
      p.dispose();
      final restored = AppPreferencesController(storage);
      await restored.ready;
      expect(restored.value.testDate, date);
      expect(restored.value.datePromptSeen, true);
      expect(restored.value.reminderStatus, 'scheduled');
      await TestDateService(restored, reminders).clear();
      expect(restored.value.testDate, isNull);
      expect(reminders.date, isNull);
      expect(reminders.enabled, false);
      restored.dispose();
    },
  );
  test(
    'notification refusal or device failure preserves the saved countdown date',
    () async {
      final p = AppPreferencesController(MemoryStorage());
      await p.ready;
      final reminders = FakeReminders()..status = 'blocked';
      final service = TestDateService(p, reminders);
      final date = DateTime.now().toUtc().add(const Duration(days: 2));
      await service.save(date, true);
      expect(p.value.testDate, date);
      expect(p.value.reminderStatus, 'blocked');
      reminders.fail = true;
      await service.save(date.add(const Duration(days: 1)), true);
      expect(p.value.testDate, date.add(const Duration(days: 1)));
      expect(p.value.reminderStatus, 'unavailable');
      p.dispose();
    },
  );
  test(
    'failed preference saves do not publish a date or schedule notifications',
    () async {
      final storage = MemoryStorage();
      final p = AppPreferencesController(storage);
      await p.ready;
      storage.fail = true;
      final reminders = FakeReminders();
      await expectLater(
        TestDateService(
          p,
          reminders,
        ).save(DateTime.now().add(const Duration(days: 3)), true),
        throwsStateError,
      );
      expect(p.value.testDate, isNull);
      expect(reminders.date, isNull);
      p.dispose();
    },
  );
  test(
    'reminders exclude elapsed times and countdown handles the test boundary',
    () {
      final date = DateTime.utc(2027, 1, 1, 10);
      expect(
        reminderTimes(date, date.subtract(const Duration(days: 2))),
        hasLength(2),
      );
      expect(reminderTimes(date, date.subtract(const Duration(hours: 2))), [
        date.subtract(const Duration(hours: 1)),
      ]);
      expect(
        reminderTimes(date, date.subtract(const Duration(minutes: 30))),
        isEmpty,
      );
      expect(
        countdownText(
          date,
          date.subtract(
            const Duration(days: 1, hours: 2, minutes: 3, seconds: 4),
          ),
        ),
        '1d 2h 3m 4s',
      );
      expect(countdownText(date, date), 'Your test date has arrived');
      expect(
        countdownText(date, date.add(const Duration(seconds: 1))),
        'Your test date has arrived',
      );
    },
  );
  test(
    'ratings wait for usage and completed tests then persist a 120-day cooldown',
    () async {
      var now = DateTime.utc(2026, 12, 1);
      final storage = MemoryStorage();
      final p = AppPreferencesController(storage, clock: () => now);
      await p.ready;
      final store = FakeStore();
      final review = ReviewService(p, store, clock: () => now);
      await review.maybeRequest(3);
      expect(store.requests, 0);
      now = now.add(const Duration(days: 3));
      await review.maybeRequest(2);
      expect(store.requests, 0);
      await Future.wait([review.maybeRequest(3), review.maybeRequest(3)]);
      expect(store.requests, 1);
      p.dispose();
      final restored = AppPreferencesController(storage, clock: () => now);
      await restored.ready;
      final next = ReviewService(restored, store, clock: () => now);
      now = now.add(const Duration(days: 119));
      await next.maybeRequest(8);
      expect(store.requests, 1);
      now = now.add(const Duration(days: 1));
      await next.maybeRequest(8);
      expect(store.requests, 2);
      restored.dispose();
    },
  );
  test(
    'unavailable store does not consume a rating request or interrupt practice',
    () async {
      final now = DateTime.utc(2026, 12, 9);
      final p = AppPreferencesController(
        MemoryStorage(),
        clock: () => now.subtract(const Duration(days: 4)),
      );
      await p.ready;
      final store = FakeStore()..available = false;
      await ReviewService(p, store, clock: () => now).maybeRequest(3);
      expect(store.requests, 0);
      expect(p.value.lastReviewRequest, isNull);
      p.dispose();
    },
  );
}
