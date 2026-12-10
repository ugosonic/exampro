import 'package:flutter_test/flutter_test.dart';
import 'package:exampro/core/offline/question_bank.dart';
import 'package:exampro/core/purchases/content_access.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'bundled UK Tests 1–3 and only their questions are free in both modes',
    () async {
      final bank = await QuestionBank.load();
      final free = ContentAccess(bank, false);
      expect(free.availableExams.map((e) => e.id), [7, 10, 11]);
      expect(free.orderedExams, hasLength(115));
      for (final exam in free.availableExams) {
        expect(exam.questionIds, hasLength(24));
        expect(free.canStart(exam.id, exam.questionIds), isTrue);
        expect(
          free.canStart(exam.id, exam.questionIds.reversed.toList()),
          isTrue,
        );
      }
      final paid = free.orderedExams[3];
      expect(free.canExam(paid.id), isFalse);
      expect(free.canStart(paid.id, paid.questionIds), isFalse);
      final paidOnly = bank.questions
          .firstWhere((q) => !free.freeQuestionIds.contains(q.id))
          .id;
      expect(free.canStart(7, [paidOnly]), isFalse);
      expect(free.canStart(0, [paidOnly]), isFalse);
      expect(free.canStart(0, free.freeQuestionIds.toList()), isTrue);
      expect(free.canStart(0, []), isFalse);
      expect(free.canExam(-1), isFalse);
      final full = ContentAccess(bank, true);
      expect(full.availableExams, hasLength(115));
      for (final exam in bank.exams) {
        expect(full.canStart(exam.id, exam.questionIds), isTrue);
      }
      expect(
        full.canStart(0, bank.questions.map((q) => q.id).toList()),
        isTrue,
      );
      expect(full.canStart(0, [-1]), isFalse);
    },
  );
}
