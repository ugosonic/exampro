import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:exampro/common/widgets/uk_brand.dart';
import 'package:exampro/core/offline/question_bank.dart';
import 'package:exampro/core/offline/practice_progress.dart';

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});
  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation;
  Timer? _timer;
  bool _elapsed = false;
  @override
  void initState() {
    super.initState();
    _animation = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..forward();
    _timer = Timer(const Duration(seconds: 8), () {
      if (mounted) {
        setState(() => _elapsed = true);
        _leave();
      }
    });
  }

  void _leave() {
    if (!mounted || !_elapsed) return;
    if (ref.read(questionBankProvider).hasValue &&
        ref.read(practiceProgressProvider).hasValue) {
      final p = ref.read(practiceProgressProvider).requireValue;
      context.go(p.sessions.isEmpty ? '/auth' : '/dashboard');
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bank = ref.watch(questionBankProvider),
        progress = ref.watch(practiceProgressProvider);
    if (_elapsed && bank.hasValue && progress.hasValue) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _leave();
      });
    }
    final error = bank.hasError || progress.hasError;
    return Scaffold(
      backgroundColor: ukNavy,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: _animation,
          builder: (context, child) {
            final t = _animation.value;
            final reduced = MediaQuery.disableAnimationsOf(context);
            final entrance = reduced
                ? 1.0
                : Curves.easeOutCubic.transform((t / .24).clamp(0, 1));
            final reveal = ((t - .38) / .18).clamp(0.0, 1.0);
            return Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                children: [
                  const Spacer(),
                  Opacity(
                    opacity: entrance,
                    child: Transform.translate(
                      offset: Offset(0, (1 - entrance) * 30),
                      child: Transform.rotate(
                        angle: reduced ? 0 : (1 - entrance) * -.2,
                        child: Transform.scale(
                          scale:
                              .65 +
                              entrance * .35 +
                              (reduced ? 0 : math.sin(t * math.pi * 4) * .015),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(46),
                              boxShadow: [
                                BoxShadow(
                                  color: ukBlue.withValues(alpha: .25),
                                  blurRadius: 60,
                                  spreadRadius: 8,
                                ),
                              ],
                            ),
                            child: const UkLogo(size: 164),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'LIFE IN THE UK',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'TEST',
                    style: TextStyle(
                      color: Color(0xFFAABBE0),
                      fontSize: 15,
                      letterSpacing: 3,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Opacity(
                    opacity: reveal,
                    child: Column(
                      children: [
                        const Text(
                          'Your next chapter starts here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          t < .72
                              ? 'Learn. Practise. Feel prepared.'
                              : 'UK questions. Offline practice. Saved progress.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFFAABBE0),
                            height: 1.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  const Text(
                    'ZENOVTECH',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 3,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const SelectableText(
                    'info@zenovtech.com',
                    style: TextStyle(color: Color(0xFFAABBE0), fontSize: 13),
                  ),
                  const SizedBox(height: 24),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: t,
                      minHeight: 3,
                      color: ukRed,
                      backgroundColor: Colors.white12,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (error)
                    TextButton(
                      onPressed: () {
                        ref.invalidate(questionBankProvider);
                        ref.read(practiceProgressProvider.notifier).retry();
                      },
                      child: const Text(
                        'Could not open offline content. Tap to retry.',
                        style: TextStyle(color: Colors.white),
                      ),
                    )
                  else
                    Text(
                      _elapsed
                          ? 'Opening your offline library…'
                          : 'Made for your UK journey',
                      style: const TextStyle(
                        color: Color(0xFF8195BC),
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
