import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:exampro/core/preferences/app_preferences.dart';
import 'package:exampro/features/test_date/test_date_service.dart';

class TestCountdownCard extends ConsumerStatefulWidget {
  final DateTime Function()? clock;
  const TestCountdownCard({super.key, this.clock});
  @override
  ConsumerState<TestCountdownCard> createState() => _TestCountdownCardState();
}

class _TestCountdownCardState extends ConsumerState<TestCountdownCard> {
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted &&
          ref.read(appPreferencesProvider).valueOrNull?.testDate != null) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ref
      .watch(appPreferencesProvider)
      .when(
        loading: () => const SizedBox.shrink(),
        error: (_, _) => Card(
          child: ListTile(
            title: const Text('Could not open your test date'),
            trailing: TextButton(
              onPressed: () =>
                  ref.read(appPreferencesProvider.notifier).retry(),
              child: const Text('Retry'),
            ),
          ),
        ),
        data: (p) => Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.calendar_month_outlined),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        p.testDate == null
                            ? 'When is your test?'
                            : 'Your test countdown',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (p.testDate == null)
                  const Text('Set a date when you are ready. This is optional.')
                else ...[
                  Text(
                    countdownText(
                      p.testDate!,
                      widget.clock?.call() ?? DateTime.now(),
                    ),
                    key: const Key('test_countdown'),
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    DateFormat(
                      'EEE, d MMM yyyy • HH:mm',
                    ).format(p.testDate!.toLocal()),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    reminderStatusText(p.reminderStatus),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: () => context.push('/test-date'),
                  icon: const Icon(Icons.edit_calendar_outlined),
                  label: Text(
                    p.testDate == null ? 'Set test date' : 'Change test date',
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
