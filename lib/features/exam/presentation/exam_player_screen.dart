import 'package:exampro/core/purchases/content_access.dart';
import 'package:exampro/features/purchases/unlock_screen.dart';
import 'package:exampro/core/reviews/review_service.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:exampro/common/widgets/uk_brand.dart';
import 'package:exampro/core/offline/question_bank.dart';
import 'package:exampro/core/offline/practice_progress.dart';

class ExamPlayerScreen extends ConsumerStatefulWidget {
  final String examId;
  const ExamPlayerScreen({super.key, required this.examId});
  @override
  ConsumerState<ExamPlayerScreen> createState() => _ExamPlayerScreenState();
}

class _ExamPlayerScreenState extends ConsumerState<ExamPlayerScreen> {
  Timer? _timer;
  bool _busy = false, _reviewQueued = false;
  String? _error;
  PracticeSession? get _session => ref
      .read(practiceProgressProvider)
      .valueOrNull
      ?.sessions
      .where((s) => s.id.toString() == widget.examId)
      .firstOrNull;
  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final s = _session;
      if (s != null &&
          !s.complete &&
          s.deadline != null &&
          ref.read(contentAccessProvider)?.canStart(s.examId, s.questionIds) ==
              true) {
        if (!DateTime.now().toUtc().isBefore(s.deadline!) && !_busy) {
          _save(() => ref.read(practiceProgressProvider.notifier).finish(s.id));
        }
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _save(Future<void> Function() operation) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await operation();
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not save your progress. Please retry before leaving.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _finish(PracticeSession s) async {
    final unanswered = s.questionIds
        .where((id) => (s.answers[id] ?? []).isEmpty)
        .length;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Finish this test?'),
        content: Text(
          unanswered > 0
              ? 'You have $unanswered unanswered questions. They will count as incorrect.'
              : 'Your answers are ready to mark.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep practising'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Finish test'),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      await _save(
        () => ref.read(practiceProgressProvider.notifier).finish(s.id),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bank = ref.watch(questionBankProvider).valueOrNull;
    final progress = ref.watch(practiceProgressProvider).valueOrNull;
    final s = progress?.sessions
        .where((s) => s.id.toString() == widget.examId)
        .firstOrNull;
    final theme = Theme.of(context);
    if (bank == null || progress == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (s == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This saved test could not be found.')),
      );
    }
    if (ref.watch(contentAccessProvider)?.canStart(s.examId, s.questionIds) !=
        true) {
      return const UnlockScreen();
    }
    if (s.complete) {
      if (!_reviewQueued) {
        _reviewQueued = true;
        final route = ModalRoute.of(context);
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          await Future<void>.delayed(const Duration(seconds: 2));
          if (!mounted || route?.isCurrent != true) return;
          final completed =
              ref
                  .read(practiceProgressProvider)
                  .valueOrNull
                  ?.sessions
                  .where(
                    (session) =>
                        session.complete &&
                        session.examId != 0 &&
                        session.questionIds.length == 24,
                  )
                  .length ??
              0;
          await ref.read(reviewServiceProvider).maybeRequest(completed);
        });
      }
      return _results(context, s, bank);
    }
    final q = bank.byId[s.questionIds[s.index]];
    if (q == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(
          child: Text('This question is not in the offline bank.'),
        ),
      );
    }
    final selected = s.answers[q.id] ?? <int>[];
    final checked = s.checked.contains(q.id) && s.mode != 'mock';
    final remaining = s.deadline
        ?.difference(DateTime.now().toUtc())
        .inSeconds
        .clamp(0, 2700);
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.mode == 'mock' ? 'UK timed test' : 'UK practice'),
          actions: [
            if (remaining != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Center(
                  child: Text(
                    '${(remaining ~/ 60).toString().padLeft(2, '0')}:${(remaining % 60).toString().padLeft(2, '0')}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: remaining < 300 ? theme.colorScheme.error : null,
                    ),
                  ),
                ),
              ),
            IconButton(
              tooltip: progress.saved.contains(q.id)
                  ? 'Remove bookmark'
                  : 'Save question',
              onPressed: _busy
                  ? null
                  : () => _save(
                      () => ref
                          .read(practiceProgressProvider.notifier)
                          .bookmark(q.id),
                    ),
              icon: Icon(
                progress.saved.contains(q.id)
                    ? Icons.bookmark
                    : Icons.bookmark_border,
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'QUESTION ${s.index + 1} OF ${s.questionIds.length}',
                            style: theme.textTheme.labelMedium?.copyWith(
                              letterSpacing: 1.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Icon(
                          _error != null
                              ? Icons.error_outline
                              : _busy
                              ? Icons.sync
                              : Icons.check_circle_outline,
                          size: 15,
                          color: _error != null
                              ? theme.colorScheme.error
                              : theme.colorScheme.secondary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _error != null
                              ? 'Save failed'
                              : _busy
                              ? 'Saving…'
                              : 'Saved offline',
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: (s.index + 1) / s.questionIds.length,
                        minHeight: 5,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(22),
                  children: [
                    Text(
                      q.topic.toUpperCase(),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.primary,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      q.text,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      q.answers.length > 1
                          ? 'Choose ${q.answers.length} answers'
                          : 'Choose one answer',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 22),
                    for (var i = 0; i < q.options.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Builder(
                          builder: (context) {
                            final isSelected = selected.contains(i),
                                correct = q.answers.contains(i);
                            final colour = checked
                                ? (correct
                                      ? const Color(0xFF17846C)
                                      : isSelected
                                      ? theme.colorScheme.error
                                      : theme.colorScheme.outlineVariant)
                                : isSelected
                                ? theme.colorScheme.primary
                                : theme.colorScheme.outlineVariant;
                            return Semantics(
                              button: true,
                              selected: isSelected,
                              label: 'Option ${i + 1}: ${q.options[i]}',
                              child: Material(
                                color: checked && correct
                                    ? const Color(
                                        0xFF17846C,
                                      ).withValues(alpha: .10)
                                    : isSelected
                                    ? theme.colorScheme.primaryContainer
                                    : theme.colorScheme.surface,
                                borderRadius: BorderRadius.circular(18),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(18),
                                  onTap: _busy || checked
                                      ? null
                                      : () => _save(() async {
                                          final next = q.answers.length == 1
                                              ? <int>[i]
                                              : <int>[...selected];
                                          if (q.answers.length > 1) {
                                            if (next.contains(i)) {
                                              next.remove(i);
                                            } else if (next.length <
                                                q.answers.length) {
                                              next.add(i);
                                            }
                                          }
                                          await ref
                                              .read(
                                                practiceProgressProvider
                                                    .notifier,
                                              )
                                              .select(s.id, q.id, next);
                                        }),
                                  child: Container(
                                    padding: const EdgeInsets.all(18),
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: colour,
                                        width: isSelected || checked && correct
                                            ? 1.8
                                            : 1,
                                      ),
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          checked && correct
                                              ? Icons.check_circle
                                              : checked && isSelected
                                              ? Icons.cancel_outlined
                                              : q.answers.length > 1
                                              ? (isSelected
                                                    ? Icons.check_box
                                                    : Icons
                                                          .check_box_outline_blank)
                                              : (isSelected
                                                    ? Icons.radio_button_checked
                                                    : Icons.radio_button_off),
                                          color: colour,
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Text(
                                            q.options[i],
                                            style: theme.textTheme.bodyLarge
                                                ?.copyWith(height: 1.4),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    if (checked)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    q.isCorrect(selected)
                                        ? Icons.check_circle
                                        : Icons.lightbulb_outline,
                                    color: theme.colorScheme.secondary,
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    q.isCorrect(selected)
                                        ? 'Well done!'
                                        : 'Keep learning',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(
                                q.explanation.isEmpty
                                    ? 'Correct answer: ${q.answers.map((i) => q.options[i]).join(', ')}'
                                    : q.explanation,
                                style: const TextStyle(height: 1.6),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: Text(
                          _error!,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: _busy ? null : () => _finish(s),
                      child: const Text('Finish and see results'),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 12, 22, 18),
                child: Row(
                  children: [
                    OutlinedButton(
                      onPressed: _busy || s.index == 0
                          ? null
                          : () => _save(
                              () => ref
                                  .read(practiceProgressProvider.notifier)
                                  .move(s.id, s.index - 1),
                            ),
                      child: const Icon(Icons.arrow_back_rounded),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _busy
                            ? null
                            : s.mode != 'mock' && !checked
                            ? selected.length == q.answers.length
                                  ? () => _save(
                                      () => ref
                                          .read(
                                            practiceProgressProvider.notifier,
                                          )
                                          .check(s.id, q.id),
                                    )
                                  : null
                            : s.index < s.questionIds.length - 1
                            ? () => _save(
                                () => ref
                                    .read(practiceProgressProvider.notifier)
                                    .move(s.id, s.index + 1),
                              )
                            : () => _finish(s),
                        child: Text(
                          s.mode != 'mock' && !checked
                              ? 'Check answer'
                              : s.index == s.questionIds.length - 1
                              ? 'Finish test'
                              : 'Next question',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _results(BuildContext context, PracticeSession s, QuestionBank bank) {
    final theme = Theme.of(context);
    final correct =
        s.archivedCorrect ??
        s.questionIds
            .where(
              (id) => bank.byId[id]?.isCorrect(s.answers[id] ?? []) ?? false,
            )
            .length;
    final percent =
        s.archivedPercent ?? (correct * 100 / s.questionIds.length).round();
    final passed = s.archivedPercent != null
        ? percent >= 75
        : correct / s.questionIds.length >= .75;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Your result'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Back to home',
          onPressed: () => context.go('/dashboard'),
        ),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(22),
        itemCount: s.questionIds.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Column(
              children: [
                Icon(
                  passed
                      ? Icons.workspace_premium_outlined
                      : Icons.auto_stories_outlined,
                  size: 62,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  '$percent%',
                  style: theme.textTheme.displayLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  passed
                      ? 'Practice target reached'
                      : 'Every attempt is progress',
                  style: theme.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  '$correct of ${s.questionIds.length} correct · 75% target',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                const OfflinePill(),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => context.go('/dashboard'),
                    child: const Text('Back to home'),
                  ),
                ),
                const SizedBox(height: 28),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Review your answers',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                const SizedBox(height: 16),
              ],
            );
          }
          final q = bank.byId[s.questionIds[i - 1]];
          if (q == null) return const SizedBox.shrink();
          final answers = s.answers[q.id] ?? <int>[];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              child: ExpansionTile(
                leading: Icon(
                  q.isCorrect(answers)
                      ? Icons.check_circle_outline
                      : Icons.cancel_outlined,
                  color: q.isCorrect(answers)
                      ? theme.colorScheme.secondary
                      : theme.colorScheme.error,
                ),
                title: Text(
                  q.text,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Your answer: ${answers.isEmpty ? 'Unanswered' : answers.map((x) => q.options[x]).join(', ')}',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Correct answer: ${q.answers.map((x) => q.options[x]).join(', ')}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      q.explanation,
                      style: const TextStyle(height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
