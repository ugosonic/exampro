import 'package:exampro/features/onboarding/presentation/welcome_screen.dart';
import 'package:exampro/core/offline/question_bank.dart';
import 'package:exampro/core/offline/practice_progress.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:golden_toolkit/golden_toolkit.dart';
import '../unit/offline_practice_test.dart' show MemoryStorage;

void main() {
  testGoldens('UK welcome identity', (tester) async {
    await loadAppFonts();
    final widget = ProviderScope(
      overrides: [
        questionBankProvider.overrideWith(
          (ref) async => QuestionBank(const [], const []),
        ),
        progressStorageProvider.overrideWithValue(MemoryStorage()),
      ],
      child: const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: WelcomeScreen(),
      ),
    );
    await tester.pumpWidgetBuilder(widget, surfaceSize: const Size(430, 932));
    await tester.pump(const Duration(seconds: 4));
    await screenMatchesGolden(
      tester,
      'uk_welcome',
      customPump: (tester) async {
        await tester.pump();
      },
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
