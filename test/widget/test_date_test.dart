import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:exampro/core/preferences/app_preferences.dart';
import 'package:exampro/core/notifications/notifications.dart';
import 'package:exampro/features/test_date/test_date_screen.dart';
import 'package:exampro/features/test_date/test_countdown_card.dart';
import '../unit/offline_practice_test.dart' show MemoryStorage;
import '../unit/study_plan_test.dart' show FakeReminders;

class InstantPreferencesStorage extends MemoryStorage {
  @override
  Future<void> save(Map<String, dynamic> next) async {
    data = next;
  }
}

void main() {
  testWidgets(
    'calendar confirmation saves the selected date and schedules opted-in reminders',
    (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final storage = InstantPreferencesStorage();
      final reminders = FakeReminders();
      final router = GoRouter(
        initialLocation: '/test-date',
        routes: [
          GoRoute(
            path: '/test-date',
            builder: (_, _) => const TestDateScreen(),
          ),
          GoRoute(
            path: '/dashboard',
            builder: (_, _) =>
                const Scaffold(body: Text('Saved date destination')),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesStorageProvider.overrideWithValue(storage),
            testRemindersProvider.overrideWithValue(reminders),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('choose_test_date')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Choose test date'), findsNothing);
      await tester.scrollUntilVisible(
        find.byKey(const Key('save_test_date')),
        250,
      );
      await tester.tap(find.byKey(const Key('save_test_date')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pumpAndSettle();
      expect(find.text('Saved date destination'), findsOneWidget);
      expect(
        DateTime.parse(
          storage.data['testDate'] as String,
        ).isAfter(DateTime.now()),
        true,
      );
      expect(storage.data['reminderStatus'], 'scheduled');
      expect(reminders.enabled, true);
      await tester.pumpWidget(const SizedBox.shrink());
      router.dispose();
    },
  );
  testWidgets(
    'test-date setup can be skipped without picking a date or asking permission',
    (tester) async {
      final storage = MemoryStorage();
      final router = GoRouter(
        initialLocation: '/test-date',
        routes: [
          GoRoute(
            path: '/test-date',
            builder: (_, _) => const TestDateScreen(),
          ),
          GoRoute(
            path: '/dashboard',
            builder: (_, _) => const Scaffold(body: Text('Practice is ready')),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [preferencesStorageProvider.overrideWithValue(storage)],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      final save = tester.widget<FilledButton>(
        find.byKey(const Key('save_test_date')),
      );
      expect(save.onPressed, isNull);
      await tester.ensureVisible(find.byKey(const Key('skip_test_date')));
      await tester.tap(find.byKey(const Key('skip_test_date')));
      await tester.pumpAndSettle();
      expect(find.text('Practice is ready'), findsOneWidget);
      expect(storage.data['datePromptSeen'], true);
      expect(storage.data['testDate'], isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      router.dispose();
    },
  );
  testWidgets('saved date displays a countdown that ticks', (tester) async {
    final storage = MemoryStorage();
    var now = DateTime.utc(2026, 12, 9);
    final date = now.add(const Duration(days: 4));
    storage.data = AppPreferences(
      firstUsedAt: DateTime.now(),
      testDate: date,
    ).toJson();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [preferencesStorageProvider.overrideWithValue(storage)],
        child: MaterialApp(
          home: Scaffold(body: TestCountdownCard(clock: () => now)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('test_countdown')), findsOneWidget);
    expect(find.text('Change test date'), findsOneWidget);
    expect(find.text('4d 0h 0m 0s'), findsOneWidget);
    now = now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('3d 23h 59m 59s'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
