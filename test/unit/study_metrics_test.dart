import 'package:flutter_test/flutter_test.dart';
import 'package:exampro/core/offline/question_bank.dart';
import 'package:exampro/core/offline/practice_progress.dart';
import 'package:exampro/features/dashboard/study_metrics.dart';

void main() {
  final now = DateTime.utc(2026, 12, 9);
  final bank = QuestionBank([
    for (var id = 1; id <= 100; id++)
      UkQuestion(
        id: id,
        text: 'Q',
        options: const ['A', 'B'],
        answers: const [0],
        explanation: '',
        topic: 'Topic',
        chapter: (id - 1) ~/ 20 + 1,
      ),
  ], []);
  PracticeSession mock(int index, {DateTime? end, int wrong = 0}) {
    final ids = List.generate(24, (i) => (i * 4 + index) % 100 + 1);
    return PracticeSession(
      id: index,
      examId: 7,
      title: 'Mock',
      mode: 'mock',
      questionIds: ids,
      startedAt: now.subtract(const Duration(hours: 1)),
      endedAt: end ?? now,
      answers: {
        for (var i = 0; i < ids.length; i++) ids[i]: [i < wrong ? 1 : 0],
      },
    );
  }

  final coverage = PracticeSession(
    id: 999,
    examId: 0,
    title: 'Study',
    mode: 'practice',
    questionIds: bank.questions.map((q) => q.id).toList(),
    startedAt: now.subtract(const Duration(days: 1)),
    answers: {
      for (final q in bank.questions) q.id: [0],
    },
    checked: bank.questions.map((q) => q.id).toSet(),
  );
  test('new learner has zero readiness and all questions remaining', () {
    final m = StudyMetrics.calculate(bank, const PracticeProgress(), now: now);
    expect(m.readiness, 0);
    expect(m.answered, 0);
    expect(m.remaining, 100);
    expect(m.ready, false);
    final one = StudyMetrics.calculate(
      bank,
      PracticeProgress(
        sessions: [
          coverage.copy(
            answers: {
              1: [0],
            },
            checked: {1},
          ),
        ],
      ),
      now: now,
    );
    expect(one.readiness, lessThan(5));
  });
  test(
    'unchecked selections do not count and repeat answers use latest evidence',
    () {
      final old = coverage.copy(
        answers: {
          1: [0],
        },
        checked: {1},
      );
      final newer = PracticeSession(
        id: 2,
        examId: 0,
        title: '',
        mode: 'practice',
        questionIds: [1, 2],
        startedAt: now,
        answers: const {
          1: [1],
          2: [0],
        },
        checked: const {1},
      );
      final m = StudyMetrics.calculate(
        bank,
        PracticeProgress(sessions: [old, newer]),
        now: now,
      );
      expect(m.answered, 1);
      expect(m.correct, 0);
      expect(m.revise, 1);
      expect(m.remaining, 99);
    },
  );
  test(
    'full coverage and three distinct successful recent mocks can be ready',
    () {
      final m = StudyMetrics.calculate(
        bank,
        PracticeProgress(sessions: [coverage, mock(1), mock(2), mock(3)]),
        now: now,
      );
      expect(m.ready, true);
      expect(m.readiness, 100);
    },
  );
  test(
    'actual review timestamp wins over the age of an ongoing study session',
    () {
      final ongoing = coverage.copy(
        answers: {
          1: [1],
        },
        checked: {1},
        reviewedAt: {1: now},
      );
      final newerSession = PracticeSession(
        id: 3,
        examId: 0,
        title: '',
        mode: 'practice',
        questionIds: [1],
        startedAt: now.subtract(const Duration(hours: 1)),
        answers: const {
          1: [0],
        },
        checked: const {1},
      );
      final m = StudyMetrics.calculate(
        bank,
        PracticeProgress(sessions: [ongoing, newerSession]),
        now: now,
      );
      expect(m.correct, 0);
    },
  );
  test(
    'same question set, old results, and failing mocks do not establish readiness',
    () {
      final same = mock(1);
      final repeated = [same, same, same];
      final m = StudyMetrics.calculate(
        bank,
        PracticeProgress(sessions: [coverage, ...repeated]),
        now: now,
      );
      expect(m.qualifyingMocks, 1);
      expect(m.ready, false);
      final old = StudyMetrics.calculate(
        bank,
        PracticeProgress(
          sessions: [
            coverage,
            mock(1, end: now.subtract(const Duration(days: 31))),
            mock(2),
            mock(3, wrong: 7),
          ],
        ),
        now: now,
      );
      expect(old.ready, false);
      expect(old.readiness, lessThan(80));
    },
  );
  test('a percentage-only cloud summary cannot hide an earlier valid mock', () {
    final one = mock(1, end: now.subtract(const Duration(minutes: 1)));
    final archive = PracticeSession(
      id: 10,
      examId: 7,
      title: 'Cloud summary',
      mode: 'mock',
      questionIds: one.questionIds,
      startedAt: one.startedAt,
      endedAt: now,
      archivedPercent: 100,
    );
    final m = StudyMetrics.calculate(
      bank,
      PracticeProgress(sessions: [coverage, one, mock(2), mock(3), archive]),
      now: now,
    );
    expect(m.qualifyingMocks, 3);
    expect(m.ready, true);
  });
}
