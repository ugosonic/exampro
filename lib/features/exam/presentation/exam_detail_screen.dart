import 'package:exampro/core/purchases/content_access.dart';
import 'package:exampro/features/purchases/unlock_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:exampro/core/offline/question_bank.dart';
import 'package:exampro/core/offline/practice_progress.dart';
import 'package:exampro/common/widgets/uk_brand.dart';

class ExamDetailScreen extends ConsumerStatefulWidget {
  final String examId;
  const ExamDetailScreen({super.key, required this.examId});
  @override
  ConsumerState<ExamDetailScreen> createState() => _ExamDetailScreenState();
}

class _ExamDetailScreenState extends ConsumerState<ExamDetailScreen> {
  bool _timed = false, _busy = false;
  String? _error;
  @override
  Widget build(BuildContext context) {
    final bank = ref.watch(questionBankProvider).valueOrNull;
    final progress = ref.watch(practiceProgressProvider).valueOrNull;
    final exam = bank?.exams
        .where((e) => e.id.toString() == widget.examId)
        .firstOrNull;
    final theme = Theme.of(context);
    if (bank == null || progress == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (exam == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This UK test is not available.')),
      );
    }
    if (ref.watch(contentAccessProvider)?.canExam(exam.id) != true) {
      return const UnlockScreen();
    }
    final active = progress.sessions
        .where((s) => s.examId == exam.id && !s.complete)
        .lastOrNull;
    return Scaffold(
      appBar: AppBar(title: const Text('Prepare for your test')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const UkLogo(size: 92),
            const SizedBox(height: 24),
            const OfflinePill(),
            const SizedBox(height: 20),
            Text(
              exam.title,
              style: theme.textTheme.headlineLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              exam.topic,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 28),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  children: [
                    _row(
                      Icons.quiz_outlined,
                      '${exam.questionIds.length} questions',
                      'Single and multiple answers',
                    ),
                    const Divider(height: 30),
                    _row(
                      Icons.timer_outlined,
                      _timed ? '45 minutes' : 'Go at your own pace',
                      _timed
                          ? 'Timer keeps running if you close the app'
                          : 'Read explanations as you learn',
                    ),
                    const Divider(height: 30),
                    _row(
                      Icons.verified_outlined,
                      '75% to pass',
                      'Your progress saves after every answer',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: false,
                  label: Text('Practice'),
                  icon: Icon(Icons.menu_book_outlined),
                ),
                ButtonSegment(
                  value: true,
                  label: Text('Timed test'),
                  icon: Icon(Icons.timer_outlined),
                ),
              ],
              selected: {_timed},
              onSelectionChanged: _busy
                  ? null
                  : (s) => setState(() => _timed = s.first),
            ),
            const SizedBox(height: 24),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  _error!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            FilledButton.icon(
              onPressed: _busy
                  ? null
                  : () async {
                      setState(() {
                        _busy = true;
                        _error = null;
                      });
                      try {
                        if (active != null) {
                          if (mounted) context.push('/player/${active.id}');
                        } else {
                          await ref
                              .read(practiceProgressProvider.notifier)
                              .start(
                                examId: exam.id,
                                title: exam.title,
                                questionIds: exam.questionIds,
                                timed: _timed,
                              );
                          if (context.mounted) {
                            context.push(
                              '/player/${ref.read(practiceProgressProvider).requireValue.active!.id}',
                            );
                          }
                        }
                      } catch (_) {
                        if (mounted) {
                          setState(
                            () => _error =
                                'Could not save this test. Please try again.',
                          );
                        }
                      } finally {
                        if (mounted) setState(() => _busy = false);
                      }
                    },
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(
                _busy
                    ? 'Saving…'
                    : active != null
                    ? 'Resume test'
                    : 'Start ${_timed ? 'timed test' : 'practice'}',
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Everything is saved on this device. You can update your results online from Profile.',
              textAlign: TextAlign.center,
              style: TextStyle(height: 1.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(IconData icon, String title, String subtitle) => Row(
    children: [
      Icon(icon),
      const SizedBox(width: 16),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(subtitle),
          ],
        ),
      ),
    ],
  );
}
