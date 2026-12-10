import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:exampro/core/offline/question_bank.dart';
import 'package:exampro/core/purchases/purchase_controller.dart';

const freeUkExamIds = [
  7,
  10,
  11,
]; // UK Test 1, UK Test 2, UK Test 3. Stable across filters/shuffles.

class ContentAccess {
  final QuestionBank bank;
  final bool full;
  ContentAccess(this.bank, this.full);
  List<UkExam> get orderedExams => [
    for (final id in freeUkExamIds) ...bank.exams.where((e) => e.id == id),
    ...bank.exams.where((e) => !freeUkExamIds.contains(e.id)),
  ];
  List<UkExam> get availableExams => full
      ? orderedExams
      : orderedExams.where((e) => freeUkExamIds.contains(e.id)).toList();
  late final Set<int> freeQuestionIds = {
    for (final e in bank.exams.where((e) => freeUkExamIds.contains(e.id)))
      ...e.questionIds,
  };
  bool canExam(int id) =>
      bank.exams.any((e) => e.id == id) && (full || freeUkExamIds.contains(id));
  bool canQuestion(int id) =>
      bank.byId.containsKey(id) && (full || freeQuestionIds.contains(id));
  bool canStart(int examId, List<int> ids) {
    if (ids.isEmpty || !ids.every(canQuestion)) return false;
    if (examId == 0) return true;
    if (!canExam(examId)) return false;
    final exam = bank.exams.firstWhere((e) => e.id == examId);
    return ids.every(exam.questionIds.contains);
  }
}

final contentAccessProvider = Provider<ContentAccess?>((ref) {
  final bank = ref.watch(questionBankProvider).valueOrNull;
  return bank == null
      ? null
      : ContentAccess(bank, ref.watch(fullAccessProvider));
});
