import 'package:flutter_test/flutter_test.dart';
import 'package:exampro/core/offline/library_index.dart';
import 'package:exampro/core/offline/question_bank.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'encrypted bank has a complete unique chapter/topic index and stable subject regressions',
    () async {
      final bank = await QuestionBank.load();
      final groups = indexLibrary(bank);
      final ids = groups.expand((t) => t.questionIds).toList();
      expect(ids, hasLength(2176));
      expect(ids.toSet(), hasLength(2176));
      expect(ids.toSet(), bank.byId.keys.toSet());
      for (var c = 1; c <= 5; c++) {
        expect(groups.any((t) => t.chapter == c), isTrue);
      }
      expect(groups.where((t) => t.chapter == 0).single.questionIds.toSet(), {
        103818065,
        292585224,
      });
      const subjects = {
        8: 'today',
        2067: 'government',
        2265: 'sport',
        2661: 'leisure',
        2821: 'leisure',
        2841: 'inventions',
        2849: 'arts',
        3345: 'tudors',
        2503: 'early',
        2422: 'twentieth',
        356: 'medieval',
        3682: 'arts',
      };
      for (final entry in subjects.entries) {
        expect(
          bank.byId[entry.key]!.topicKey,
          entry.value,
          reason: 'Question ID ${entry.key}',
        );
      }
      expect(
        indexLibrary(
          bank,
          query: 'capital city of Scotland',
        ).expand((t) => t.questionIds),
        contains(8),
      );
      final titles = ['UK Test 10', 'UK Test 2', 'UK Test 1']
        ..sort((a, b) => naturalTitle(a).compareTo(naturalTitle(b)));
      expect(titles, ['UK Test 1', 'UK Test 2', 'UK Test 10']);
    },
  );
}
