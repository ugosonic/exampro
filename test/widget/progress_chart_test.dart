import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:exampro/features/dashboard/progress_chart.dart';
import 'package:exampro/features/dashboard/study_metrics.dart';

void main() {
  testWidgets(
    'progress and readiness stay readable on a small screen with large text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(2),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(22),
              children: const [
                StudyProgressChart(
                  metrics: StudyMetrics(
                    total: 2176,
                    answered: 80,
                    correct: 60,
                    readiness: 51,
                    qualifyingMocks: 1,
                    ready: false,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('80'), findsOneWidget);
      expect(find.text('51% ready'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
