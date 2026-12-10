import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:exampro/core/offline/practice_progress.dart';
import 'package:exampro/core/offline/question_bank.dart';
import 'package:exampro/core/purchases/purchase_controller.dart';
import 'package:exampro/features/exam/presentation/exam_player_screen.dart';
import 'package:exampro/features/purchases/unlock_screen.dart';
import '../unit/offline_practice_test.dart' show MemoryStorage;
import '../unit/purchases_test.dart' show FakeStore, FakeVerifier;

void main() {
  testWidgets(
    'paid saved-session deep link shows unlock without exposing answers or deleting progress',
    (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = FakeStore();
      late PurchaseController purchase;
      await tester.runAsync(() async {
        purchase = PurchaseController(store, FakeVerifier(), MemoryStorage());
        await purchase.initialized;
      });
      final session = PracticeSession(
        id: 99,
        examId: 22,
        title: 'Locked test',
        mode: 'practice',
        questionIds: [2],
        startedAt: DateTime.now().toUtc(),
      );
      final progress = MemoryStorage()
        ..data = {
          'active': 'guest',
          'scopes': {
            'guest': PracticeProgress(sessions: [session]).toJson(),
          },
        };
      final bank = QuestionBank(
        const [
          UkQuestion(
            id: 1,
            text: 'Free question',
            options: ['A', 'B'],
            answers: [0],
            explanation: 'Free explanation',
            topic: 'UK',
          ),
          UkQuestion(
            id: 2,
            text: 'Paid question must stay hidden',
            options: ['A', 'B'],
            answers: [0],
            explanation: 'Paid explanation',
            topic: 'UK',
          ),
        ],
        const [
          UkExam(id: 7, title: 'UK Test 1', topic: 'UK', questionIds: [1]),
          UkExam(id: 22, title: 'UK Test 4', topic: 'UK', questionIds: [2]),
        ],
      );
      final container = ProviderContainer(
        overrides: [
          purchasesProvider.overrideWith((ref) => purchase),
          progressStorageProvider.overrideWithValue(progress),
          questionBankProvider.overrideWith((ref) async => bank),
        ],
      );
      await tester.runAsync(() async {
        await container.read(practiceProgressProvider.notifier).ready;
        await container.read(questionBankProvider.future);
      });
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: ExamPlayerScreen(examId: '99')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(UnlockScreen), findsOneWidget);
      expect(find.text('Paid question must stay hidden'), findsNothing);
      expect(find.text('Paid explanation'), findsNothing);
      expect(find.text('Unlock all — £5.00'), findsOneWidget);
      expect(
        container.read(practiceProgressProvider).value!.sessions.single.id,
        99,
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('restore_purchases')),
        300,
      );
      await tester.tap(find.byKey(const Key('restore_purchases')));
      await tester.pumpAndSettle();
      expect(store.restores, 1);
      expect(purchase.value.unlocked, isFalse);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await store.events.close();
    },
  );
}
