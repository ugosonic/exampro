import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:exampro/core/offline/progress_store.dart';

class AppPreferences {
  final DateTime firstUsedAt;
  final bool datePromptSeen;
  final DateTime? testDate, lastReviewRequest;
  final bool reminders;
  final String reminderStatus;
  final bool studyReminders;
  final int studyMinute;
  final String studyReminderStatus;
  const AppPreferences({
    required this.firstUsedAt,
    this.datePromptSeen = false,
    this.testDate,
    this.lastReviewRequest,
    this.reminders = false,
    this.reminderStatus = 'off',
    this.studyReminders = false,
    this.studyMinute = 19 * 60,
    this.studyReminderStatus = 'off',
  });
  AppPreferences copy({
    bool? datePromptSeen,
    DateTime? testDate,
    bool clearTestDate = false,
    DateTime? lastReviewRequest,
    bool? reminders,
    String? reminderStatus,
    bool? studyReminders,
    int? studyMinute,
    String? studyReminderStatus,
  }) => AppPreferences(
    firstUsedAt: firstUsedAt,
    datePromptSeen: datePromptSeen ?? this.datePromptSeen,
    testDate: clearTestDate ? null : testDate ?? this.testDate,
    lastReviewRequest: lastReviewRequest ?? this.lastReviewRequest,
    reminders: reminders ?? this.reminders,
    reminderStatus: reminderStatus ?? this.reminderStatus,
    studyReminders: studyReminders ?? this.studyReminders,
    studyMinute: studyMinute ?? this.studyMinute,
    studyReminderStatus: studyReminderStatus ?? this.studyReminderStatus,
  );
  Map<String, dynamic> toJson() => {
    'firstUsedAt': firstUsedAt.toIso8601String(),
    'datePromptSeen': datePromptSeen,
    'testDate': testDate?.toIso8601String(),
    'lastReviewRequest': lastReviewRequest?.toIso8601String(),
    'reminders': reminders,
    'reminderStatus': reminderStatus,
    'studyReminders': studyReminders,
    'studyMinute': studyMinute,
    'studyReminderStatus': studyReminderStatus,
  };
  factory AppPreferences.fromJson(Map<String, dynamic> j, DateTime now) =>
      AppPreferences(
        firstUsedAt:
            DateTime.tryParse(j['firstUsedAt']?.toString() ?? '') ?? now,
        datePromptSeen: j['datePromptSeen'] == true,
        testDate: DateTime.tryParse(j['testDate']?.toString() ?? ''),
        lastReviewRequest: DateTime.tryParse(
          j['lastReviewRequest']?.toString() ?? '',
        ),
        reminders: j['reminders'] == true,
        reminderStatus: j['reminderStatus'] as String? ?? 'off',
        studyReminders: j['studyReminders'] == true,
        studyMinute: (j['studyMinute'] as int? ?? 1140).clamp(0, 1439),
        studyReminderStatus: j['studyReminderStatus'] as String? ?? 'off',
      );
}

final preferencesStorageProvider = Provider<ProgressStorage>(
  (ref) => EncryptedProgressStorage(
    filename: 'uk_preferences_v1.enc',
    keyName: 'uk_preferences_aes256_v1',
  ),
);
final appPreferencesProvider =
    StateNotifierProvider<AppPreferencesController, AsyncValue<AppPreferences>>(
      (ref) => AppPreferencesController(ref.watch(preferencesStorageProvider)),
    );

class AppPreferencesController
    extends StateNotifier<AsyncValue<AppPreferences>> {
  final ProgressStorage storage;
  final DateTime Function() clock;
  late final Future<void> ready;
  Future<void> _writes = Future.value();
  AppPreferencesController(this.storage, {DateTime Function()? clock})
    : clock = clock ?? DateTime.now,
      super(const AsyncLoading()) {
    ready = _load();
  }
  AppPreferences get value => state.requireValue;
  Future<void> _load() async {
    try {
      final raw = await storage.load();
      final prefs = AppPreferences.fromJson(raw, clock().toUtc());
      if (raw.isEmpty) await storage.save(prefs.toJson());
      if (mounted) state = AsyncData(prefs);
    } catch (e, st) {
      if (mounted) state = AsyncError(e, st);
    }
  }

  Future<void> retry() => _load();
  Future<void> change(AppPreferences Function(AppPreferences) update) {
    final write = _writes.then((_) async {
      await ready;
      final next = update(value);
      await storage.save(next.toJson());
      if (mounted) state = AsyncData(next);
    });
    _writes = write.catchError((Object _) {});
    return write;
  }
}
