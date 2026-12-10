import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:exampro/core/preferences/app_preferences.dart';

abstract class StoreReview {
  Future<bool> isAvailable();
  Future<void> request();
}

class NativeStoreReview implements StoreReview {
  @override
  Future<bool> isAvailable() => InAppReview.instance.isAvailable();
  @override
  Future<void> request() => InAppReview.instance.requestReview();
}

final storeReviewProvider = Provider<StoreReview>((ref) => NativeStoreReview());
final reviewServiceProvider = Provider<ReviewService>(
  (ref) => ReviewService(
    ref.watch(appPreferencesProvider.notifier),
    ref.watch(storeReviewProvider),
  ),
);

bool reviewEligible(AppPreferences p, int completedTests, DateTime now) =>
    completedTests >= 3 &&
    now.difference(p.firstUsedAt) >= const Duration(days: 3) &&
    (p.lastReviewRequest == null ||
        now.difference(p.lastReviewRequest!) >= const Duration(days: 120));

class ReviewService {
  final AppPreferencesController preferences;
  final StoreReview store;
  final DateTime Function() clock;
  bool _busy = false;
  ReviewService(this.preferences, this.store, {DateTime Function()? clock})
    : clock = clock ?? DateTime.now;
  Future<void> maybeRequest(int completedTests) async {
    if (_busy) return;
    _busy = true;
    try {
      await preferences.ready;
      final now = clock().toUtc();
      if (!reviewEligible(preferences.value, completedTests, now) ||
          !await store.isAvailable()) {
        return;
      }
      await preferences.change((p) => p.copy(lastReviewRequest: now));
      await store.request();
    } catch (_) {
      // Store availability must never interrupt practice or saving results.
    } finally {
      _busy = false;
    }
  }
}
