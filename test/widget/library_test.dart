import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:exampro/core/offline/question_bank.dart';
import 'package:exampro/core/offline/practice_progress.dart';
import 'package:exampro/core/purchases/purchase_controller.dart';
import 'package:exampro/features/catalog/presentation/categories_screen.dart';
import '../widget/practice_entry_test.dart' show InstantStorage;

void main() {
  testWidgets(
    'topic practice offers only free questions and retains purchase gating',
    (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final bank = QuestionBank(
        const [
          UkQuestion(
            id: 1,
            text: 'Free stem',
            options: ['A', 'B'],
            answers: [0],
            explanation: '',
            topic: 'Values practice',
            topicKey: 'values',
            chapter: 1,
          ),
          UkQuestion(
            id: 2,
            text: 'Paid stem',
            options: ['A', 'B'],
            answers: [0],
            explanation: '',
            topic: 'Values practice',
            topicKey: 'values',
            chapter: 1,
          ),
        ],
        const [
          UkExam(
            id: 7,
            title: 'UK Test 1',
            topic: 'Mixed questions',
            questionIds: [1],
          ),
          UkExam(
            id: 90,
            title: 'UK Test 4',
            topic: 'Mixed questions',
            questionIds: [2],
          ),
        ],
      );
      final container = ProviderContainer(
        overrides: [
          fullAccessProvider.overrideWithValue(false),
          questionBankProvider.overrideWith((ref) async => bank),
          progressStorageProvider.overrideWithValue(InstantStorage()),
        ],
      );
      await container.read(practiceProgressProvider.notifier).ready;
      final router = GoRouter(
        initialLocation: '/categories',
        routes: [
          GoRoute(
            path: '/categories',
            builder: (_, _) => const CategoriesScreen(),
          ),
          GoRoute(
            path: '/player/:id',
            builder: (_, _) => const Scaffold(body: Text('Practice opened')),
          ),
          GoRoute(
            path: '/unlock',
            builder: (_, _) => const Scaffold(body: Text('Upgrade opened')),
          ),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('The values and principles of the UK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Values practice'));
      await tester.pumpAndSettle();
      expect(find.text('Paid stem'), findsNothing);
      expect(find.text('Upgrade'), findsWidgets);
      await tester.tap(find.text('Practise free questions'));
      await tester.pumpAndSettle();
      final session = container
          .read(practiceProgressProvider)
          .requireValue
          .active!;
      expect(session.examId, 0);
      expect(session.questionIds, [1]);
      expect(find.text('Practice opened'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      router.dispose();
      container.dispose();
    },
  );
}
