import 'package:exampro/common/widgets/upgrade_button.dart';
import 'package:exampro/features/dashboard/study_metrics.dart';
import 'package:exampro/features/dashboard/progress_chart.dart';
import 'package:exampro/features/study_reminders/study_reminder_card.dart';
import 'package:exampro/core/purchases/content_access.dart';
import 'package:exampro/core/purchases/purchase_controller.dart';
import 'package:exampro/core/preferences/app_preferences.dart';
import 'package:exampro/features/test_date/test_countdown_card.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:exampro/common/widgets/uk_brand.dart';
import 'package:exampro/core/offline/question_bank.dart';
import 'package:exampro/core/offline/practice_progress.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});
  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _offerDate());
  }

  Future<void> _offerDate() async {
    final preferences = ref.read(appPreferencesProvider.notifier);
    await preferences.ready;
    if (!mounted ||
        !ref.read(appPreferencesProvider).hasValue ||
        preferences.value.datePromptSeen) {
      return;
    }
    if (ModalRoute.of(context)?.isCurrent != true) return;
    try {
      await preferences.change((p) => p.copy(datePromptSeen: true));
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        context.push('/test-date');
      }
    } catch (_) {
      /* The date card offers retry without blocking practice. */
    }
  }

  Future<void> _start(
    BuildContext context,
    WidgetRef ref,
    QuestionBank bank, {
    bool timed = false,
    bool saved = false,
    bool all = false,
  }) async {
    final progress = ref.read(practiceProgressProvider).requireValue;
    final access = ref.read(contentAccessProvider)!;
    var ids = saved
        ? progress.saved.toList()
        : bank.questions.map((q) => q.id).toList();
    var examId = 0;
    ids = ids.where(access.canQuestion).toList();
    if (!all && !saved) {
      final available = access.availableExams;
      if (available.isEmpty) return;
      final exam = available[Random().nextInt(available.length)];
      ids = List<int>.from(exam.questionIds);
      examId = exam.id;
    }
    if (ids.isEmpty) {
      context.push('/unlock');
      return;
    }
    try {
      await ref
          .read(practiceProgressProvider.notifier)
          .start(
            examId: examId,
            title: saved
                ? 'Saved questions'
                : all
                ? 'All UK questions'
                : timed
                ? 'Quick mock test'
                : 'Practice test',
            questionIds: ids,
            timed: timed,
          );
      if (context.mounted) {
        context.push(
          '/player/${ref.read(practiceProgressProvider).requireValue.active!.id}',
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save your test. Please try again.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bank = ref.watch(questionBankProvider),
        progress = ref.watch(practiceProgressProvider);
    final theme = Theme.of(context);
    final full = ref.watch(fullAccessProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            UkLogo(size: 36),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Life in the UK',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Profile',
            onPressed: () => context.push('/profile'),
            icon: const Icon(Icons.person_outline),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        onDestinationSelected: (i) {
          if (i == 1) context.push('/categories');
          if (i == 2) context.push('/profile');
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.space_dashboard_outlined),
            selectedIcon: Icon(Icons.space_dashboard),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.quiz_outlined),
            label: 'UK tests',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
      body: bank.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(questionBankProvider),
            child: const Text('Retry opening offline questions'),
          ),
        ),
        data: (b) => progress.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, st) => SaveError(
            error: e,
            retry: () => ref.read(practiceProgressProvider.notifier).retry(),
          ),
          data: (p) {
            final metrics = StudyMetrics.calculate(b, p);
            final completed = p.sessions.where((s) => s.complete).toList();
            final latest = completed.isEmpty ? null : completed.last;
            final score = latest?.questionIds
                .where(
                  (id) =>
                      b.byId[id]?.isCorrect(latest.answers[id] ?? []) ?? false,
                )
                .length;
            return ListView(
              padding: const EdgeInsets.all(22),
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    Text('Your progress', style: theme.textTheme.titleLarge),
                    if (!full) const UpgradeButton(),
                  ],
                ),
                const SizedBox(height: 12),
                StudyProgressChart(metrics: metrics),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () => p.active != null
                      ? context.push('/player/${p.active!.id}')
                      : _start(context, ref, b),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(
                    p.active != null ? 'Continue learning' : 'Start practice',
                  ),
                ),
                const SizedBox(height: 14),
                const StudyReminderCard(),
                const SizedBox(height: 16),
                const TestCountdownCard(),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Make today count',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const OfflinePill(),
                  ],
                ),
                const SizedBox(height: 16),
                _action(
                  context,
                  'Practice test',
                  '24 questions. No timer. Learn after every answer.',
                  Icons.edit_note_rounded,
                  () => _start(context, ref, b),
                ),
                const SizedBox(height: 12),
                _action(
                  context,
                  'Browse UK tests',
                  '24 questions. Your pace.',
                  Icons.menu_book_rounded,
                  () => context.push('/categories'),
                ),
                const SizedBox(height: 12),
                _action(
                  context,
                  'Timed mock test',
                  '24 questions · 45 minutes · 75% to pass',
                  Icons.timer_outlined,
                  () => _start(context, ref, b, timed: true),
                ),
                const SizedBox(height: 12),
                _action(
                  context,
                  full ? 'Study all questions' : 'Study free questions',
                  full
                      ? 'Work through the complete offline bank'
                      : 'Practise the questions from Tests 1, 2 and 3',
                  Icons.auto_stories_outlined,
                  () => _start(context, ref, b, all: true),
                ),
                const SizedBox(height: 12),
                _action(
                  context,
                  'Saved questions',
                  '${p.saved.length} bookmarked for another look',
                  Icons.bookmark_border_rounded,
                  p.saved.isEmpty
                      ? null
                      : () => _start(context, ref, b, saved: true),
                ),
                const SizedBox(height: 24),
                Text(
                  'Your latest result',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: latest == null
                        ? const Row(
                            children: [
                              Icon(Icons.insights_outlined),
                              SizedBox(width: 14),
                              Expanded(
                                child: Text(
                                  'Your results will appear here after your first test.',
                                ),
                              ),
                            ],
                          )
                        : ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(latest.title),
                            subtitle: const Text('Saved on this device'),
                            trailing: Text(
                              '${latest.archivedPercent ?? ((score ?? 0) * 100 / latest.questionIds.length).round()}%',
                              style: theme.textTheme.headlineSmall,
                            ),
                            onTap: () => context.push('/player/${latest.id}'),
                          ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Independent study support. Use the official handbook alongside your practice.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _action(
    BuildContext c,
    String title,
    String subtitle,
    IconData icon,
    VoidCallback? tap,
  ) => Card(
    child: ListTile(
      enabled: tap != null,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
      leading: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(c).colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, color: Theme.of(c).colorScheme.onPrimaryContainer),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(subtitle),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: tap,
    ),
  );
}
