import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:exampro/core/preferences/app_preferences.dart';
import 'package:exampro/core/notifications/notifications.dart';

final testDateServiceProvider = Provider<TestDateService>(
  (ref) => TestDateService(
    ref.watch(appPreferencesProvider.notifier),
    ref.watch(testRemindersProvider),
  ),
);

class TestDateService {
  final AppPreferencesController preferences;
  final TestReminders reminders;
  TestDateService(this.preferences, this.reminders);
  Future<void> save(DateTime date, bool enabled) async {
    if (!date.isAfter(DateTime.now())) {
      throw ArgumentError('Choose a future test date and time.');
    }
    await preferences.change(
      (p) => p.copy(
        testDate: date.toUtc(),
        datePromptSeen: true,
        reminders: enabled,
        reminderStatus: enabled ? 'pending' : 'off',
      ),
    );
    String status;
    try {
      status = await reminders.replace(date, enabled: enabled);
    } catch (_) {
      status = 'unavailable';
    }
    await preferences.change((p) => p.copy(reminderStatus: status));
  }

  Future<void> clear() async {
    await reminders.replace(null, enabled: false);
    await preferences.change(
      (p) => p.copy(
        clearTestDate: true,
        datePromptSeen: true,
        reminders: false,
        reminderStatus: 'off',
      ),
    );
  }
}

String countdownText(DateTime date, DateTime now) {
  final remaining = date.difference(now);
  if (remaining <= Duration.zero) return 'Your test date has arrived';
  return '${remaining.inDays}d ${remaining.inHours % 24}h ${remaining.inMinutes % 60}m ${remaining.inSeconds % 60}s';
}

String reminderStatusText(String status) => switch (status) {
  'scheduled' =>
    'Reminders set for one day and one hour before, when still in the future. Delivery time may vary with device settings.',
  'blocked' =>
    'Date saved. Notifications are off in device settings. Enable them and save again to receive reminders.',
  'unavailable' =>
    'Date saved. Reminders could not be scheduled on this device. Try saving again.',
  'tooSoon' =>
    'Date saved. The one-day and one-hour reminder times have already passed.',
  'pending' =>
    'Date saved. Reminder setup needs finishing; open and save your test date again.',
  _ => 'Reminders are off. Your countdown stays available.',
};
