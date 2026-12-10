import 'package:exampro/core/purchases/purchase_controller.dart';
import 'package:exampro/app/router.dart';
import 'package:exampro/app/theme/app_theme.dart';
import 'package:exampro/app/theme/theme_controller.dart';
import 'package:exampro/features/auth/application/session_initializer.dart';
import 'package:exampro/common/widgets/uk_brand.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:exampro/features/study_reminders/study_reminder_card.dart';

class ExamProApp extends ConsumerWidget {
  const ExamProApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(sessionInitializerProvider);
    ref.watch(purchasesProvider);
    return StudyReminderLifecycle(
      child: MaterialApp.router(
        title: ukAppName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ref.watch(themeModeProvider),
        routerConfig: ref.watch(appRouterProvider),
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en', 'GB')],
      ),
    );
  }
}
