import 'package:exampro/core/purchases/purchase_controller.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:exampro/core/offline/practice_progress.dart';
import 'package:exampro/core/offline/question_bank.dart';
import 'package:exampro/core/preferences/app_preferences.dart';
import 'package:exampro/features/dashboard/presentation/dashboard_screen.dart';
import '../unit/offline_practice_test.dart' show MemoryStorage;

class InstantStorage extends MemoryStorage {
  @override
  Future<void> save(Map<String, dynamic> next) async {
    data = Map<String, dynamic>.from(jsonDecode(jsonEncode(next)) as Map);
  }
}

void main() {
  testWidgets(
    'practice entry starts an untimed 24-question test and preserves an existing session',
    (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final prefs = MemoryStorage()
        ..data = AppPreferences(
          firstUsedAt: DateTime.now(),
          datePromptSeen: true,
        ).toJson();
      final ids = List.generate(24, (i) => i + 1);
      final bank = QuestionBank(
        [
          for (final id in ids)
            UkQuestion(
              id: id,
              text: 'UK question $id',
              options: const ['A', 'B'],
              answers: const [0],
              explanation: 'A',
              topic: 'UK',
            ),
        ],
        [UkExam(id: 7, title: 'UK test', topic: 'UK', questionIds: ids)],
      );
      final oldSession = PracticeSession(
        id: 901,
        examId: 7,
        title: 'Existing timed test',
        mode: 'mock',
        questionIds: ids,
        startedAt: DateTime.now().toUtc(),
        deadline: DateTime.now().toUtc().add(const Duration(minutes: 45)),
      );
      final progressStorage = InstantStorage()
        ..data = {
          'active': 'guest',
          'scopes': {
            'guest': PracticeProgress(sessions: [oldSession]).toJson(),
          },
        };
      final container = ProviderContainer(
        overrides: [
          fullAccessProvider.overrideWithValue(false),
          preferencesStorageProvider.overrideWithValue(prefs),
          progressStorageProvider.overrideWithValue(progressStorage),
          questionBankProvider.overrideWith((ref) async => bank),
        ],
      );
      final ctrl = container.read(practiceProgressProvider.notifier);
      await ctrl.ready;
      final oldId = ctrl.value.active!.id;
      final router = GoRouter(
        initialLocation: '/dashboard',
        routes: [
          GoRoute(
            path: '/dashboard',
            builder: (_, _) => const DashboardScreen(),
          ),
          GoRoute(
            path: '/player/:id',
            builder: (_, _) =>
                const Scaffold(body: Text('Practice destination')),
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
      await tester.scrollUntilVisible(find.text('Practice test'), 350);
      await tester.tap(find.text('Practice test'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pumpAndSettle();
      expect(ctrl.value.sessions, hasLength(2));
      expect(find.text('Practice destination'), findsOneWidget);
      expect(ctrl.value.sessions.first.id, oldId);
      expect(ctrl.value.active!.examId, 7);
      expect(ctrl.value.active!.mode, 'practice');
      expect(ctrl.value.active!.deadline, isNull);
      expect(ctrl.value.active!.questionIds.toSet(), hasLength(24));
      await tester.pumpWidget(const SizedBox.shrink());
      router.dispose();
      container.dispose();
    },
  );
}
