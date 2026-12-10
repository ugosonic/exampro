import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:exampro/core/preferences/app_preferences.dart';
import 'package:exampro/features/test_date/test_date_service.dart';

class TestDateScreen extends ConsumerStatefulWidget {
  const TestDateScreen({super.key});
  @override
  ConsumerState<TestDateScreen> createState() => _TestDateScreenState();
}

class _TestDateScreenState extends ConsumerState<TestDateScreen> {
  DateTime? _date;
  TimeOfDay _time = const TimeOfDay(hour: 9, minute: 0);
  bool _reminders = true, _loaded = false, _busy = false;
  String? _error;
  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/dashboard');
    }
  }

  Future<void> _save() async {
    if (_date == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final date = DateTime(
        _date!.year,
        _date!.month,
        _date!.day,
        _time.hour,
        _time.minute,
      );
      await ref.read(testDateServiceProvider).save(date, _reminders);
      if (mounted) _leave();
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not save. Choose a future date and time, then try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _skip() async {
    setState(() => _busy = true);
    try {
      await ref
          .read(appPreferencesProvider.notifier)
          .change((p) => p.copy(datePromptSeen: true));
      if (mounted) _leave();
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not save your preference. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Your test date'),
          actions: [
            TextButton(
              key: const Key('skip_test_date'),
              onPressed: _busy || !prefs.hasValue ? null : _skip,
              child: const Text('Skip'),
            ),
          ],
        ),
        body: prefs.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: TextButton(
              onPressed: () =>
                  ref.read(appPreferencesProvider.notifier).retry(),
              child: const Text('Retry opening your saved date'),
            ),
          ),
          data: (p) {
            if (!_loaded) {
              _loaded = true;
              _date = p.testDate?.toLocal();
              if (_date != null) _time = TimeOfDay.fromDateTime(_date!);
              _reminders = p.testDate == null || p.reminders;
            }
            return ListView(
              padding: const EdgeInsets.all(24),
              children: [
                const Icon(Icons.calendar_month_outlined, size: 64),
                const SizedBox(height: 24),
                Text(
                  'Something to work towards.',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Already booked your Life in the UK test? Add the date to see a live countdown. You can skip this and set it later from Home or Profile.',
                  style: TextStyle(height: 1.6),
                ),
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  key: const Key('choose_test_date'),
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text(
                    _date == null
                        ? 'Choose test date'
                        : DateFormat('EEEE, d MMMM yyyy').format(_date!),
                  ),
                  onPressed: _busy
                      ? null
                      : () async {
                          final now = DateTime.now();
                          final today = DateTime(now.year, now.month, now.day);
                          final latest = DateTime(
                            now.year + 5,
                            now.month,
                            now.day,
                          );
                          final initial =
                              _date != null &&
                                  !_date!.isBefore(today) &&
                                  !_date!.isAfter(latest)
                              ? _date!
                              : today.add(const Duration(days: 30));
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: initial,
                            firstDate: today,
                            lastDate: latest,
                          );
                          if (picked != null && mounted) {
                            setState(() => _date = picked);
                          }
                        },
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.schedule),
                  label: Text(_time.format(context)),
                  onPressed: _busy
                      ? null
                      : () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: _time,
                          );
                          if (picked != null && mounted) {
                            setState(() => _time = picked);
                          }
                        },
                ),
                const SizedBox(height: 8),
                const Text(
                  'Date and time use your device’s local time.',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 20),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Remind me before my test'),
                  subtitle: const Text(
                    'A local notification one day and one hour before. Notification permission is optional.',
                  ),
                  value: _reminders,
                  onChanged: _busy
                      ? null
                      : (v) => setState(() => _reminders = v),
                ),
                if (p.testDate != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(reminderStatusText(p.reminderStatus)),
                  ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                const SizedBox(height: 24),
                FilledButton(
                  key: const Key('save_test_date'),
                  onPressed: _busy || _date == null ? null : _save,
                  child: Text(_busy ? 'Saving…' : 'Save test date'),
                ),
                if (p.testDate != null)
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () async {
                            setState(() => _busy = true);
                            try {
                              await ref.read(testDateServiceProvider).clear();
                              if (mounted) _leave();
                            } catch (_) {
                              if (mounted) {
                                setState(
                                  () => _error =
                                      'Could not remove the reminder. Please try again.',
                                );
                              }
                            } finally {
                              if (mounted) setState(() => _busy = false);
                            }
                          },
                    child: const Text('Remove test date and reminders'),
                  ),
                const SizedBox(height: 16),
                const Text(
                  'This is a personal reminder. It does not book or change your official test.',
                  style: TextStyle(fontSize: 12, height: 1.5),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
