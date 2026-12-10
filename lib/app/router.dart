import 'package:exampro/features/purchases/unlock_screen.dart';
import 'package:exampro/features/test_date/test_date_screen.dart';
import 'package:exampro/features/auth/presentation/sign_in_screen.dart';
import 'package:exampro/features/dashboard/presentation/dashboard_screen.dart';
import 'package:exampro/features/catalog/presentation/categories_screen.dart';
import 'package:exampro/features/exam/presentation/exam_player_screen.dart';
import 'package:exampro/features/exam/presentation/exam_detail_screen.dart';
import 'package:exampro/features/profile/presentation/profile_screen.dart';
import 'package:exampro/features/onboarding/presentation/welcome_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: '/welcome',
    routes: [
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/unlock',
        builder: (context, state) => const UnlockScreen(),
      ),
      GoRoute(path: '/onboarding', redirect: (context, state) => '/auth'),
      GoRoute(
        path: '/test-date',
        builder: (context, state) => const TestDateScreen(),
      ),
      GoRoute(path: '/auth', builder: (context, state) => const SignInScreen()),
      GoRoute(
        path: '/dashboard',
        builder: (context, state) => const DashboardScreen(),
      ),
      GoRoute(
        path: '/categories',
        builder: (context, state) => const CategoriesScreen(),
      ),
      GoRoute(
        path: '/exam/:id',
        builder: (context, state) =>
            ExamDetailScreen(examId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/player/:id',
        builder: (context, state) =>
            ExamPlayerScreen(examId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/profile',
        builder: (context, state) => const ProfileScreen(),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
