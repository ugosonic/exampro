import 'package:exampro/features/onboarding/presentation/welcome_screen.dart';
import 'package:exampro/features/auth/presentation/sign_in_screen.dart';
import 'package:exampro/core/offline/question_bank.dart';
import 'package:exampro/core/offline/practice_progress.dart';
import 'package:exampro/app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import '../unit/offline_practice_test.dart' show MemoryStorage;

void main() {
  testWidgets('welcome lasts eight seconds and shows Zenovtech contact', (
    tester,
  ) async {
    final bank = QuestionBank(const [], const []);
    final router = GoRouter(
      initialLocation: '/welcome',
      routes: [
        GoRoute(path: '/welcome', builder: (c, s) => const WelcomeScreen()),
        GoRoute(
          path: '/auth',
          builder: (c, s) => const Scaffold(body: Text('Login destination')),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          questionBankProvider.overrideWith((ref) async => bank),
          progressStorageProvider.overrideWithValue(MemoryStorage()),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('ZENOVTECH'), findsOneWidget);
    expect(find.text('info@zenovtech.com'), findsOneWidget);
    expect(find.text('Login destination'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Login destination'), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Login destination'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    router.dispose();
  });
  testWidgets('password visibility toggles and offline entry stays available', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [progressStorageProvider.overrideWithValue(MemoryStorage())],
        child: MaterialApp(theme: AppTheme.light, home: const SignInScreen()),
      ),
    );
    await tester.pumpAndSettle();
    final password = find.byKey(const Key('password_field'));
    expect(tester.widget<TextField>(password).obscureText, isTrue);
    await tester.ensureVisible(find.byKey(const Key('password_visibility')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('password_visibility')));
    await tester.pump();
    expect(tester.widget<TextField>(password).obscureText, isFalse);
    expect(find.byKey(const Key('offline_continue')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
