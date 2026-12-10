import 'package:exampro/core/offline/question_bank.dart';

const handbookChapters = {
  1: 'The values and principles of the UK',
  2: 'What is the UK?',
  3: 'A long and illustrious history',
  4: 'A modern, thriving society',
  5: 'The UK government, the law and your role',
};
const topicOrder = [
  'values',
  'citizenship',
  'nations',
  'early',
  'medieval',
  'tudors',
  'global',
  'twentieth',
  'postwar',
  'inventions',
  'today',
  'religion',
  'traditions',
  'sport',
  'arts',
  'leisure',
  'places',
  'democracy',
  'constitution',
  'government',
  'international',
  'law',
  'community',
  'extra',
];

class LibraryTopic {
  final int chapter;
  final String key, title;
  final List<int> questionIds;
  LibraryTopic(this.chapter, this.key, this.title, this.questionIds);
}

List<LibraryTopic> indexLibrary(QuestionBank bank, {String query = ''}) {
  final groups = <String, LibraryTopic>{};
  final search = query.trim().toLowerCase();
  for (final q in bank.questions) {
    final chapterName = handbookChapters[q.chapter] ?? 'Additional practice';
    if (search.isNotEmpty &&
        !('$chapterName ${q.topic} ${q.text}').toLowerCase().contains(search)) {
      continue;
    }
    final key = q.topicKey.isEmpty ? q.topic : q.topicKey;
    final group = groups.putIfAbsent(
      key,
      () => LibraryTopic(q.chapter, key, q.topic, []),
    );
    group.questionIds.add(q.id);
  }
  int order(String key) {
    final index = topicOrder.indexOf(key);
    return index < 0 ? 999 : index;
  }

  return groups.values.toList()
    ..sort((a, b) => order(a.key).compareTo(order(b.key)));
}

String naturalTitle(String title) => title.toLowerCase().replaceAllMapped(
  RegExp(r'\d+'),
  (match) => match[0]!.padLeft(8, '0'),
);
