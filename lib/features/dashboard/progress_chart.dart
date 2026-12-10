import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:exampro/features/dashboard/study_metrics.dart';

const progressGreen = Color(0xFF27CDB5);
const progressAmber = Color(0xFFFFC857);
const progressGrey = Color(0xFF53617B);

class StudyProgressChart extends StatelessWidget {
  final StudyMetrics metrics;
  const StudyProgressChart({super.key, required this.metrics});
  @override
  Widget build(BuildContext context) {
    final answered = metrics.answered, total = metrics.total;
    final ready = metrics.readiness;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 950);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: total == 0 ? 0 : answered / total),
              duration: duration,
              curve: Curves.easeOutCubic,
              builder: (context, value, child) => Semantics(
                label: '$answered of $total questions answered',
                excludeSemantics: true,
                child: SizedBox(
                  width: 220,
                  height: 220,
                  child: CustomPaint(
                    painter: _RingPainter(
                      value,
                      answered == 0 ? 0 : metrics.correct / answered,
                    ),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$answered',
                                style: Theme.of(context).textTheme.displaySmall
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const Text('answered'),
                              Text(
                                'of $total',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 18,
              runSpacing: 8,
              children: [
                _legend(progressGreen, metrics.correct, 'Correct'),
                _legend(progressAmber, metrics.revise, 'Revise'),
                _legend(progressGrey, metrics.remaining, 'Remaining'),
              ],
            ),
            const Divider(height: 32),
            Row(
              children: [
                Icon(
                  metrics.ready
                      ? Icons.verified_outlined
                      : Icons.insights_outlined,
                  color: metrics.ready ? progressGreen : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$ready% ready',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                        ),
                      ),
                      Text(
                        metrics.ready
                            ? 'Ready for the test'
                            : 'Keep practising',
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'How readiness is estimated',
                  icon: const Icon(Icons.info_outline, size: 20),
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    showDragHandle: true,
                    builder: (context) => const SafeArea(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'A study estimate, not a pass prediction.\n\n'
                          '40% chapter coverage: up to 20 different questions answered correctly per chapter.\n'
                          '30% accuracy: latest checked answers, building evidence up to 100 questions.\n'
                          '30% timed mocks: three different 24-question mixed tests in the last 30 days.\n\n'
                          'Ready means at least 80%, all five chapters covered, and 75% or more on each of those three mocks. The score stays below 80% until these checks are met. Repeating the same mock does not count as a different test.',
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _legend(Color color, int count, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(Icons.circle, size: 9, color: color),
      const SizedBox(width: 6),
      Flexible(
        child: Text('$count $label', style: const TextStyle(fontSize: 12)),
      ),
    ],
  );
}

class _RingPainter extends CustomPainter {
  final double answered, correctRatio;
  _RingPainter(this.answered, this.correctRatio);
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final ring = rect.deflate(13);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 17;
    canvas.drawArc(
      ring,
      -math.pi / 2,
      math.pi * 2,
      false,
      paint..color = progressGrey,
    );
    var start = -math.pi / 2;
    for (final segment in [
      (answered * correctRatio, progressGreen),
      (answered * (1 - correctRatio), progressAmber),
    ]) {
      final sweep = math.pi * 2 * segment.$1;
      if (sweep > 0) {
        canvas.drawArc(ring, start, sweep, false, paint..color = segment.$2);
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.answered != answered || old.correctRatio != correctRatio;
}
