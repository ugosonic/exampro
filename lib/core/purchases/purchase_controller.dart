import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:exampro/core/offline/progress_store.dart';
import 'package:exampro/core/purchases/store_gateway.dart';
import 'package:exampro/core/purchases/receipt_verifier.dart';

class PurchaseState {
  final bool unlocked, loading, buying, restoring, storeAvailable, backendReady;
  final String? price, message;
  const PurchaseState({
    this.unlocked = false,
    this.loading = true,
    this.buying = false,
    this.restoring = false,
    this.storeAvailable = false,
    this.backendReady = false,
    this.price,
    this.message,
  });
  bool get canBuy =>
      !unlocked &&
      !loading &&
      !buying &&
      !restoring &&
      storeAvailable &&
      backendReady &&
      price != null;
  PurchaseState copy({
    bool? unlocked,
    bool? loading,
    bool? buying,
    bool? restoring,
    bool? storeAvailable,
    bool? backendReady,
    String? price,
    String? message,
    bool clearMessage = false,
    bool clearPrice = false,
  }) => PurchaseState(
    unlocked: unlocked ?? this.unlocked,
    loading: loading ?? this.loading,
    buying: buying ?? this.buying,
    restoring: restoring ?? this.restoring,
    storeAvailable: storeAvailable ?? this.storeAvailable,
    backendReady: backendReady ?? this.backendReady,
    price: clearPrice ? null : price ?? this.price,
    message: clearMessage ? null : message ?? this.message,
  );
}

final entitlementStorageProvider = Provider<ProgressStorage>(
  (ref) => EncryptedProgressStorage(
    filename: 'uk_purchase_entitlement_v1.enc',
    keyName: 'uk_purchase_entitlement_aes256_v1',
  ),
);
final purchasesProvider =
    StateNotifierProvider<PurchaseController, PurchaseState>(
      (ref) => PurchaseController(
        ref.watch(storeGatewayProvider),
        ref.watch(receiptVerifierProvider),
        ref.watch(entitlementStorageProvider),
      ),
    );
final fullAccessProvider = Provider<bool>(
  (ref) => ref.watch(purchasesProvider).unlocked,
);

class PurchaseController extends StateNotifier<PurchaseState> {
  PurchaseState get value => state;
  final StoreGateway store;
  final ReceiptVerifier verifier;
  final ProgressStorage storage;
  late final Future<void> ready;
  late final Future<void> initialized;
  StreamSubscription<List<StorePurchase>>? _subscription;
  Future<void> _events = Future.value();
  StoreReceipt? _cached;
  final Set<String> _processed = {}, _completed = {};
  bool _refreshing = false;
  PurchaseController(this.store, this.verifier, this.storage)
    : super(const PurchaseState()) {
    ready = _load();
    try {
      _subscription = store.updates.listen(
        (events) {
          for (final event in events) {
            _events = _events
                .then((_) async {
                  await ready;
                  if (mounted) await _handle(event);
                })
                .catchError((Object _) {
                  if (mounted) {
                    _publish(
                      state.copy(
                        buying: false,
                        message:
                            'Could not verify this purchase. Use Restore purchases to try again.',
                      ),
                    );
                  }
                });
          }
        },
        onError: (Object _) {
          if (mounted) {
            _publish(
              state.copy(
                buying: false,
                message:
                    'The store connection was interrupted. Try Restore purchases.',
              ),
            );
          }
        },
      );
    } catch (_) {
      /* Unsupported platforms retain the free tests. */
    }
    initialized = refresh();
    unawaited(initialized);
  }
  void _publish(PurchaseState next) {
    if (mounted) state = next;
  }

  Future<void> _load() async {
    try {
      final j = await storage.load();
      if (!mounted) return;
      final receipt = StoreReceipt.fromJson(
        Map<String, dynamic>.from(j['receipt'] as Map? ?? {}),
      );
      if (j['active'] == true && receipt != null) {
        _cached = receipt;
        _publish(state.copy(unlocked: true));
      }
    } catch (_) {
      if (mounted) {
        _publish(
          state.copy(
            message:
                'Could not open the saved purchase. Your progress is preserved. Try Restore purchases.',
          ),
        );
      }
    }
    if (mounted) _publish(state.copy(loading: false));
  }

  Future<void> refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      await ready;
      if (!mounted) return;
      var backend = false;
      var catalog = const StoreCatalog(available: false);
      await Future.wait([
        () async {
          try {
            backend = await verifier.isReady(store.store);
          } catch (_) {}
        }(),
        () async {
          try {
            catalog = await store.catalog();
          } catch (_) {}
        }(),
      ]);
      if (!mounted) return;
      _publish(
        state.copy(
          storeAvailable: catalog.available,
          backendReady: backend,
          price: catalog.price,
          clearPrice: catalog.price == null,
          message: state.unlocked
              ? null
              : !backend
              ? 'Purchases are not available yet. Tests 1–3 and their practice stay free.'
              : catalog.price == null
              ? 'The store could not load the unlock price. Check your connection and try again.'
              : null,
          clearMessage: !state.unlocked && backend && catalog.price != null,
        ),
      );
      // Keep a verified offline entitlement during network/service failures.
      // A definitive store revocation is applied when verification is available.
      final cached = _cached;
      if (cached != null && backend && cached.store == store.store) {
        try {
          final result = await verifier.verify(cached);
          if (!mounted) return;
          if (!result.active &&
              ['revoked', 'invalid'].contains(result.reason)) {
            // Serialize revocation with purchase delivery. An older check must
            // never overwrite a newly verified receipt or its encrypted save.
            _events = _events
                .then((_) async {
                  if (!mounted || _cached?.key != cached.key) return;
                  await storage.save({'active': false});
                  if (!mounted) return;
                  _cached = null;
                  _processed.remove(cached.key);
                  _completed.remove(cached.key);
                  _publish(
                    state.copy(
                      unlocked: false,
                      message:
                          'The store no longer confirms this unlock. You can restore purchases or continue with the free tests.',
                    ),
                  );
                })
                .catchError((Object _) {
                  /* Preserve access if the save fails. */
                });
            await _events;
          }
        } catch (_) {
          /* Offline access survives a temporary outage. */
        }
      }
    } finally {
      _refreshing = false;
    }
  }

  Future<void> buy() async {
    if (!state.canBuy) return;
    _publish(state.copy(buying: true, clearMessage: true));
    try {
      final accepted = await store.buy();
      if (!mounted) return;
      if (!accepted) {
        _publish(
          state.copy(
            buying: false,
            message: 'The store did not start the purchase. Please try again.',
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        _publish(
          state.copy(
            buying: false,
            message:
                'Could not open the store. Your free tests are still available.',
          ),
        );
      }
    }
  }

  Future<void> restore() async {
    if (state.buying || state.restoring) return;
    _publish(state.copy(restoring: true, clearMessage: true));
    try {
      await store.restore();
      if (!mounted) return;
      _publish(
        state.copy(
          message:
              'Restoration requested. Any purchases found will be checked with the store.',
        ),
      );
    } catch (_) {
      if (mounted) {
        _publish(
          state.copy(
            message:
                'Could not restore purchases. Check your store account and connection, then try again.',
          ),
        );
      }
    } finally {
      if (mounted) _publish(state.copy(restoring: false));
    }
  }

  Future<void> _handle(StorePurchase event) async {
    // Google can report cancellation/error with an empty product ID. End an
    // active checkout for that event, while still requiring a matching receipt
    // before any successful purchase can grant access.
    final unassignedTerminal =
        event.productId.isEmpty &&
        event.status != StorePurchaseStatus.pending &&
        state.buying;
    if (event.productId != unlockProductId && !unassignedTerminal) return;
    if (event.status == StorePurchaseStatus.pending) {
      _publish(
        state.copy(
          buying: true,
          message: 'Your purchase is pending store confirmation.',
        ),
      );
      return;
    }
    if (event.status == StorePurchaseStatus.canceled ||
        event.status == StorePurchaseStatus.error) {
      _publish(
        state.copy(
          buying: false,
          message: event.status == StorePurchaseStatus.canceled
              ? 'Purchase cancelled. Your free tests are still available.'
              : 'The store could not finish the purchase. Please try again.',
        ),
      );
      if (event.needsCompletion) {
        try {
          await store.complete(event);
        } catch (_) {}
      }
      return;
    }
    final receipt = event.receipt;
    if (receipt == null ||
        receipt.proof.isEmpty ||
        receipt.productId != unlockProductId ||
        receipt.store != store.store) {
      _publish(
        state.copy(
          buying: false,
          message:
              'The store did not provide a verifiable purchase. Try Restore purchases.',
        ),
      );
      return;
    }
    if (!_processed.contains(receipt.key)) {
      _publish(state.copy(buying: true, message: 'Checking your purchase…'));
      final result = await verifier.verify(receipt);
      if (!mounted) return;
      if (!result.active) {
        _publish(
          state.copy(
            buying: false,
            message:
                'This purchase has not been confirmed. Try Restore purchases once the store has finished processing it.',
          ),
        );
        return;
      }
      // Never grant content or acknowledge payment before verification AND disk save.
      await storage.save({
        'active': true,
        'productId': unlockProductId,
        'receipt': receipt.toJson(),
        'verifiedAt': DateTime.now().toUtc().toIso8601String(),
      });
      if (!mounted) return;
      _cached = receipt;
      _processed.add(receipt.key);
      _publish(
        state.copy(
          unlocked: true,
          buying: false,
          message: 'All tests and practice are unlocked on this device.',
        ),
      );
    }
    if (event.needsCompletion && !_completed.contains(receipt.key)) {
      try {
        await store.complete(event);
        _completed.add(receipt.key);
      } catch (_) {
        if (mounted) {
          _publish(
            state.copy(
              message:
                  'Your access is unlocked. Store confirmation needs another connection; use Restore purchases to retry.',
            ),
          );
        }
      }
    }
  }

  Future<void> flushEvents() => _events;
  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
