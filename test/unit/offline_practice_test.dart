import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:exampro/core/offline/question_cipher.dart';
import 'package:exampro/core/offline/question_bank.dart';
import 'package:exampro/core/offline/practice_progress.dart';
import 'package:exampro/core/offline/progress_store.dart';

class MemoryStorage implements ProgressStorage {
  Map<String, dynamic> data = {};
  bool fail = false;
  @override
  Future<Map<String, dynamic>> load() async =>
      Map<String, dynamic>.from(jsonDecode(jsonEncode(data)) as Map);
  @override
  Future<void> save(Map<String, dynamic> next) async {
    if (fail) throw StateError('Simulated disk failure');
    await Future<void>.delayed(const Duration(milliseconds: 2));
    data = Map<String, dynamic>.from(jsonDecode(jsonEncode(next)) as Map);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('encrypted question data round-trips and rejects tampering', () async {
    final key = await AesGcm.with256bits().newSecretKey();
    final clear = utf8.encode('Private question and answer');
    final sealed = await QuestionCipher.seal(clear, key);
    expect(
      utf8.decode(sealed, allowMalformed: true),
      isNot(contains('Private question')),
    );
    expect(await QuestionCipher.open(sealed, key), clear);
    sealed[sealed.length ~/ 2] ^= 1;
    await expectLater(
      QuestionCipher.open(sealed, key),
      throwsA(isA<SecretBoxAuthenticationError>()),
    );
  });
  test(
    'bundled UK bank decrypts, has no duplicate stems or invalid test links',
    () async {
      final bank = await QuestionBank.load();
      expect(bank.questions.length, greaterThanOrEqualTo(2176));
      expect(bank.exams.length, 115);
      expect(
        bank.questions.map((q) => q.id).toSet().length,
        bank.questions.length,
      );
      final stems = bank.questions
          .map((q) => q.text.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), ''))
          .toSet();
      expect(stems.length, bank.questions.length);
      for (final q in bank.questions) {
        expect(q.options.length, greaterThanOrEqualTo(2));
        expect(q.answers, isNotEmpty);
        expect(q.answers.every((i) => i >= 0 && i < q.options.length), isTrue);
      }
      for (final e in bank.exams) {
        expect(e.questionIds.toSet().length, e.questionIds.length);
        expect(e.questionIds.every(bank.byId.containsKey), isTrue);
      }
    },
  );
  test(
    'answers, position, bookmarks and completion survive a restart',
    () async {
      final disk = MemoryStorage();
      final first = PracticeController(disk);
      await first.ready;
      await first.start(
        examId: 7,
        title: 'UK test',
        questionIds: [11, 12],
        timed: true,
      );
      final id = first.value.active!.id;
      await first.select(id, 11, [0, 2]);
      await first.check(id, 11);
      await first.move(id, 1);
      await first.bookmark(11);
      final deadline = first.value.active!.deadline;
      first.dispose();
      final second = PracticeController(disk);
      await second.ready;
      expect(second.value.active!.answers[11], [0, 2]);
      expect(second.value.active!.checked, contains(11));
      expect(second.value.active!.index, 1);
      expect(second.value.active!.deadline, deadline);
      expect(second.value.saved, contains(11));
      await second.finish(id);
      second.dispose();
      final third = PracticeController(disk);
      await third.ready;
      expect(third.value.active, isNull);
      expect(third.value.sessions.single.complete, isTrue);
      third.dispose();
    },
  );
  test(
    'rapid saves stay ordered and different accounts retain separate progress',
    () async {
      final disk = MemoryStorage();
      final c = PracticeController(disk);
      await c.ready;
      await c.start(examId: 7, title: 'UK practice', questionIds: [1, 2]);
      final id = c.value.active!.id;
      await Future.wait([
        c.select(id, 1, [0]),
        c.select(id, 1, [1]),
        c.select(id, 1, [2]),
      ]);
      expect(c.value.active!.answers[1], [2]);
      await c.activateAccount('first@example.com');
      expect(c.value.sessions.length, 1);
      await c.activateAccount('second@example.com');
      expect(c.value.sessions, isEmpty);
      await c.activateAccount('first@example.com');
      expect(c.value.active!.answers[1], [2]);
      c.dispose();
    },
  );
  test(
    'failed completion never reports the test as saved and finished',
    () async {
      final disk = MemoryStorage();
      final c = PracticeController(disk);
      await c.ready;
      await c.start(examId: 7, title: 'UK test', questionIds: [1]);
      final id = c.value.active!.id;
      disk.fail = true;
      await expectLater(c.finish(id), throwsStateError);
      expect(c.value.active, isNotNull);
      expect(c.value.sessions.single.complete, isFalse);
      disk.fail = false;
      await c.finish(id);
      expect(c.value.sessions.single.complete, isTrue);
      c.dispose();
    },
  );
}
