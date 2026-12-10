import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:exampro/core/offline/content_key.dart';
import 'package:exampro/core/offline/question_cipher.dart';

class UkQuestion {
  final int id;
  final int chapter;
  final String topicKey;
  final String text, explanation, topic;
  final List<String> options;
  final List<int> answers, optionIds;
  const UkQuestion({
    required this.id,
    required this.text,
    required this.options,
    required this.answers,
    required this.explanation,
    required this.topic,
    this.optionIds = const [],
    this.chapter = 0,
    this.topicKey = '',
  });
  factory UkQuestion.fromJson(Map<String, dynamic> j) => UkQuestion(
    id: j['id'] as int,
    text: j['text'] as String,
    options: List<String>.from(j['options'] as List),
    answers: List<int>.from(j['answers'] as List),
    explanation: j['explanation'] as String,
    topic: j['topic'] as String,
    optionIds: List<int>.from(j['optionIds'] as List? ?? []),
    chapter: j['chapter'] as int? ?? 0,
    topicKey: j['topicKey'] as String? ?? '',
  );
  bool isCorrect(List<int> selected) =>
      selected.length == answers.length && answers.every(selected.contains);
}

class UkExam {
  final int id;
  final String title, topic;
  final List<int> questionIds;
  const UkExam({
    required this.id,
    required this.title,
    required this.topic,
    required this.questionIds,
  });
  factory UkExam.fromJson(Map<String, dynamic> j) => UkExam(
    id: j['id'] as int,
    title: j['title'] as String,
    topic: j['topic'] as String,
    questionIds: List<int>.from(j['questionIds'] as List),
  );
}

class QuestionBank {
  final List<UkQuestion> questions;
  final List<UkExam> exams;
  late final Map<int, UkQuestion> byId = {for (final q in questions) q.id: q};
  late final List<String> topics = questions
      .map((q) => q.topic)
      .toSet()
      .toList();
  QuestionBank(this.questions, this.exams);
  factory QuestionBank.fromJson(Map<String, dynamic> j) => QuestionBank(
    (j['questions'] as List)
        .map((q) => UkQuestion.fromJson(Map<String, dynamic>.from(q as Map)))
        .toList(),
    (j['exams'] as List)
        .map((q) => UkExam.fromJson(Map<String, dynamic>.from(q as Map)))
        .toList(),
  );
  static Future<QuestionBank> load() async {
    final bytes = await rootBundle.load('assets/content/uk_questions.enc');
    final clear = await QuestionCipher.open(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      bundledContentKey(),
    );
    return QuestionBank.fromJson(
      Map<String, dynamic>.from(jsonDecode(utf8.decode(clear)) as Map),
    );
  }
}

/// Read and decrypt once per app process. Practice never requests network content.
final questionBankProvider = FutureProvider<QuestionBank>(
  (ref) => QuestionBank.load(),
);
