import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:exampro/core/preferences/app_preferences.dart';
import 'package:exampro/core/notifications/notifications.dart';

final studyReminderServiceProvider = Provider(
  (ref) => StudyReminderService(
    ref.watch(appPreferencesProvider.notifier),
    ref.watch(learningRemindersProvider),
  ),
);

class StudyReminderService {
  final AppPreferencesController preferences;
  final LearningReminders notifications;
  Future<void> _queue = Future.value();
  StudyReminderService(this.preferences, this.notifications);
  Future<void> save(bool enabled, int minute, {bool requestPermission = true}) {
    final next = _queue.then((_) async {
      await preferences.change(
        (p) => p.copy(
          studyReminders: enabled,
          studyMinute: minute,
          studyReminderStatus: 'pending',
        ),
      );
      String status;
      try {
        status = await notifications.scheduleStudy(
          enabled,
          minute,
          requestPermission: requestPermission,
        );
      } catch (_) {
        status = 'unavailable';
      }
      await preferences.change((p) => p.copy(studyReminderStatus: status));
    });
    _queue = next.catchError((Object _) {});
    return next;
  }

  Future<void> restore() async {
    final next = _queue.then((_) async {
      await preferences.ready;
      final current = preferences.value;
      if (!current.studyReminders) return;
      String status;
      try {
        status = await notifications.scheduleStudy(
          true,
          current.studyMinute,
          requestPermission: false,
        );
      } catch (_) {
        status = 'unavailable';
      }
      if (current.studyReminderStatus != status) {
        await preferences.change((p) => p.copy(studyReminderStatus: status));
      }
    });
    _queue = next.catchError((Object _) {});
    return next;
  }
}

class StudyReminderLifecycle extends ConsumerStatefulWidget {
  final Widget child;
  const StudyReminderLifecycle({super.key, required this.child});
  @override
  ConsumerState<StudyReminderLifecycle> createState() =>
      _StudyReminderLifecycleState();
}

class _StudyReminderLifecycleState extends ConsumerState<StudyReminderLifecycle>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ref.listenManual(appPreferencesProvider, (previous, next) {
      if (previous?.valueOrNull == null &&
          next.valueOrNull?.studyReminders == true) {
        _restore();
      }
    }, fireImmediately: true);
  }

  void _restore() {
    ref.read(studyReminderServiceProvider).restore().catchError((Object _) {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _restore();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class StudyReminderCard extends ConsumerStatefulWidget {
  const StudyReminderCard({super.key});
  @override
  ConsumerState<StudyReminderCard> createState() => _StudyReminderCardState();
}

class _StudyReminderCardState extends ConsumerState<StudyReminderCard> {
  bool _busy = false;
  Future<void> _save(bool enabled, int minute) async {
    setState(() => _busy = true);
    try {
      await ref.read(studyReminderServiceProvider).save(enabled, minute);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save your reminder. Please retry.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider).valueOrNull;
    if (prefs == null) return const SizedBox.shrink();
    final time = TimeOfDay(
      hour: prefs.studyMinute ~/ 60,
      minute: prefs.studyMinute % 60,
    );
    final label = time.format(context);
    final status = switch (prefs.studyReminderStatus) {
      'blocked' => 'Allow notifications in device settings',
      'unavailable' => 'Tap to retry',
      'pending' => 'Saving…',
      _ => prefs.studyReminders ? 'Daily at $label' : 'Off',
    };
    return Card(
      child: Column(
        children: [
          SwitchListTile(
            secondary: const Icon(Icons.notifications_active_outlined),
            title: const Text('Learning reminder'),
            subtitle: Text(status),
            value: prefs.studyReminders,
            onChanged: _busy
                ? null
                : (value) => _save(value, prefs.studyMinute),
          ),
          if (prefs.studyReminders)
            TextButton.icon(
              onPressed: _busy
                  ? null
                  : () async {
                      final selected = await showTimePicker(
                        context: context,
                        initialTime: time,
                      );
                      if (selected != null && mounted) {
                        await _save(true, selected.hour * 60 + selected.minute);
                      }
                    },
              icon: const Icon(Icons.schedule, size: 18),
              label: Text('Change time · $label'),
            ),
        ],
      ),
    );
  }
}
