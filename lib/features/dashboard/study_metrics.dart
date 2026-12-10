import 'dart:math';
import 'package:exampro/core/offline/practice_progress.dart';
import 'package:exampro/core/offline/question_bank.dart';

/// Study evidence, not a probability of passing the official test.
class StudyMetrics {
  final int total, answered, correct, readiness, qualifyingMocks;
  final bool ready;
  const StudyMetrics({
    required this.total,
    required this.answered,
    required this.correct,
    required this.readiness,
    required this.qualifyingMocks,
    required this.ready,
  });
  int get remaining => total - answered;
  int get revise => answered - correct;

  factory StudyMetrics.calculate(
    QuestionBank bank,
    PracticeProgress progress, {
    DateTime? now,
  }) {
    final latest = <int, bool>{};
    final evidenceTimes = <int, DateTime>{};
    final evaluationTime = (now ?? DateTime.now()).toUtc();
    final sessions = [...progress.sessions]
      ..sort(
        (a, b) =>
            (a.endedAt ?? a.startedAt).compareTo(b.endedAt ?? b.startedAt),
      );
    for (final session in sessions) {
      final sessionIds = session.questionIds.toSet();
      for (final entry in session.answers.entries) {
        final question = bank.byId[entry.key];
        if (question == null ||
            !sessionIds.contains(entry.key) ||
            entry.value.isEmpty ||
            (!session.complete && !session.checked.contains(entry.key))) {
          continue;
        }
        final time =
            session.reviewedAt[entry.key] ??
            session.endedAt ??
            session.startedAt;
        if (evidenceTimes[entry.key]?.isAfter(time) == true) {
          continue;
        }
        evidenceTimes[entry.key] = time;
        latest[entry.key] = question.isCorrect(entry.value);
      }
    }
    final targets = <int, int>{
      for (var c = 1; c <= 5; c++)
        c: min(20, bank.questions.where((q) => q.chapter == c).length),
    };
    final covered = <int, int>{
      for (var c = 1; c <= 5; c++)
        c: latest.entries
            .where((e) => e.value && bank.byId[e.key]!.chapter == c)
            .length,
    };
    final coverage =
        targets.entries.fold<double>(
          0,
          (sum, e) =>
              sum + (e.value == 0 ? 0 : min(1.0, covered[e.key]! / e.value)),
        ) /
        5;
    final studyAnswers = latest.entries
        .where((e) => bank.byId[e.key]!.chapter > 0)
        .toList();
    final accuracy = studyAnswers.isEmpty
        ? 0.0
        : studyAnswers.where((e) => e.value).length / studyAnswers.length;
    final targetCount = targets.values.fold<int>(
      0,
      (sum, value) => sum + value,
    );
    final confidence = targetCount == 0
        ? 0.0
        : min(1.0, studyAnswers.length / targetCount);
    final cutoff = evaluationTime.subtract(const Duration(days: 30));
    final distinct = <String>{};
    final mocks = <double>[];
    for (final session in sessions.reversed) {
      final ids = [...session.questionIds]..sort();
      if (!session.complete ||
          session.mode != 'mock' ||
          session.endedAt!.isBefore(cutoff) ||
          session.endedAt!.isAfter(evaluationTime) ||
          session.answers.isEmpty ||
          ids.length != 24 ||
          ids.toSet().length != 24 ||
          ids.any(
            (id) => bank.byId[id] == null || bank.byId[id]!.chapter == 0,
          ) ||
          ids.map((id) => bank.byId[id]!.chapter).toSet().length < 3 ||
          !distinct.add(ids.join(','))) {
        continue;
      }
      final correct = ids
          .where((id) => bank.byId[id]!.isCorrect(session.answers[id] ?? []))
          .length;
      mocks.add(correct / 24);
      if (mocks.length == 3) break;
    }
    final mockEvidence = mocks.fold<double>(0, (a, b) => a + b) / 3;
    final score =
        ((coverage * .4 + accuracy * confidence * .3 + mockEvidence * .3) * 100)
            .round()
            .clamp(0, 100);
    final ready =
        score >= 80 &&
        targets.entries.every(
          (e) => e.value > 0 && covered[e.key]! >= e.value,
        ) &&
        mocks.length == 3 &&
        mocks.every((m) => m >= .75);
    return StudyMetrics(
      total: bank.byId.length,
      answered: latest.length,
      correct: latest.values.where((v) => v).length,
      readiness: ready ? score : min(score, 79),
      qualifyingMocks: mocks.length,
      ready: ready,
    );
  }
}
