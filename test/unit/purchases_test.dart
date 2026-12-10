import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:exampro/core/purchases/purchase_controller.dart';
import 'package:exampro/core/purchases/receipt_verifier.dart';
import 'package:exampro/core/purchases/store_gateway.dart';
import 'offline_practice_test.dart' show MemoryStorage;

class FakeStore implements StoreGateway {
  final events = StreamController<List<StorePurchase>>.broadcast(sync: true);
  @override
  String get store => 'google_play';
  StoreCatalog listing = const StoreCatalog(available: true, price: '£5.00');
  int buys = 0, restores = 0, completions = 0;
  bool failCompletion = false;
  @override
  Stream<List<StorePurchase>> get updates => events.stream;
  @override
  Future<StoreCatalog> catalog() async => listing;
  @override
  Future<bool> buy() async {
    buys++;
    return true;
  }

  @override
  Future<void> restore() async {
    restores++;
  }

  @override
  Future<void> complete(StorePurchase purchase) async {
    completions++;
    if (failCompletion) throw StateError('Store acknowledgement failed');
  }

  void emit(
    StorePurchaseStatus status, {
    String product = unlockProductId,
    String proof = 'test-token',
    bool complete = true,
  }) => events.add([
    StorePurchase(
      productId: product,
      status: status,
      receipt: StoreReceipt(store: store, productId: product, proof: proof),
      needsCompletion: complete,
    ),
  ]);
}

class FakeVerifier implements ReceiptVerifier {
  bool available = true, fail = false;
  int calls = 0;
  ReceiptVerification result = const ReceiptVerification(true, 'verified');
  Future<ReceiptVerification> Function(StoreReceipt)? check;
  @override
  Future<bool> isReady(String store) async => available;
  @override
  Future<ReceiptVerification> verify(StoreReceipt receipt) async {
    calls++;
    if (fail) throw StateError('offline');
    return check == null ? result : await check!(receipt);
  }
}

void main() {
  late FakeStore store;
  late FakeVerifier verifier;
  late MemoryStorage storage;
  late PurchaseController controller;
  Future<void> start() async {
    controller = PurchaseController(store, verifier, storage);
    await controller.initialized;
  }

  setUp(() {
    store = FakeStore();
    verifier = FakeVerifier();
    storage = MemoryStorage();
  });
  tearDown(() async {
    controller.dispose();
    await store.events.close();
  });

  test(
    'a failed store acknowledgement preserves saved access and remains retryable',
    () async {
      await start();
      store.failCompletion = true;
      store.emit(StorePurchaseStatus.purchased);
      await controller.flushEvents();
      expect(controller.value.unlocked, isTrue);
      expect(storage.data['active'], isTrue);
      expect(controller.value.message, contains('confirmation'));
      store.failCompletion = false;
      store.emit(StorePurchaseStatus.restored);
      await controller.flushEvents();
      expect(store.completions, 2);
      expect(verifier.calls, 1);
      store.emit(StorePurchaseStatus.restored);
      await controller.flushEvents();
      expect(store.completions, 2);
    },
  );

  test(
    'purchase is disabled until verifier and native price are available',
    () async {
      verifier.available = false;
      await start();
      await controller.buy();
      expect(store.buys, 0);
      verifier.available = true;
      await controller.refresh();
      expect(controller.value.canBuy, isTrue);
      store.listing = const StoreCatalog(available: true);
      await controller.refresh();
      expect(controller.value.canBuy, isFalse);
      expect(controller.value.price, isNull);
    },
  );
  test('pending, cancellation and wrong product never unlock', () async {
    await start();
    await controller.buy();
    expect(store.buys, 1);
    store.emit(StorePurchaseStatus.pending, complete: false);
    await controller.flushEvents();
    expect(controller.value.buying, isTrue);
    expect(controller.value.unlocked, isFalse);
    store.emit(StorePurchaseStatus.canceled, product: '', complete: false);
    store.emit(StorePurchaseStatus.purchased, product: 'another_product');
    await controller.flushEvents();
    expect(controller.value.buying, isFalse);
    expect(controller.value.unlocked, isFalse);
    expect(verifier.calls, 0);
    expect(storage.data, isEmpty);
    await controller.buy();
    store.emit(
      StorePurchaseStatus.purchased,
      product: '',
      proof: '',
      complete: false,
    );
    await controller.flushEvents();
    expect(controller.value.buying, isFalse);
    expect(controller.value.unlocked, isFalse);
    expect(verifier.calls, 0);
  });
  test(
    'verified purchase is saved before acknowledgement, duplicates complete once',
    () async {
      await start();
      store.emit(StorePurchaseStatus.purchased);
      await controller.flushEvents();
      expect(controller.value.unlocked, isTrue);
      expect(storage.data['active'], isTrue);
      expect(store.completions, 1);
      store.emit(StorePurchaseStatus.restored);
      await controller.flushEvents();
      expect(verifier.calls, 1);
      expect(store.completions, 1);
    },
  );
  test(
    'verification outage or rejected proof never acknowledges payment',
    () async {
      await start();
      verifier.fail = true;
      store.emit(StorePurchaseStatus.purchased);
      await controller.flushEvents();
      expect(controller.value.unlocked, isFalse);
      verifier.fail = false;
      verifier.result = const ReceiptVerification(false, 'pending');
      store.emit(StorePurchaseStatus.restored);
      await controller.flushEvents();
      expect(controller.value.unlocked, isFalse);
      expect(store.completions, 0);
      expect(storage.data, isEmpty);
    },
  );
  test(
    'failed disk save does not grant or acknowledge; restore can retry',
    () async {
      await start();
      storage.fail = true;
      store.emit(StorePurchaseStatus.purchased);
      await controller.flushEvents();
      expect(controller.value.unlocked, isFalse);
      expect(store.completions, 0);
      storage.fail = false;
      await controller.restore();
      expect(store.restores, 1);
      expect(controller.value.unlocked, isFalse);
      store.emit(StorePurchaseStatus.restored);
      await controller.flushEvents();
      expect(controller.value.unlocked, isTrue);
      expect(store.completions, 1);
    },
  );
  test(
    'saved verified access works offline; confirmed refund removes it',
    () async {
      storage.data = {
        'active': true,
        'receipt': const StoreReceipt(
          store: 'google_play',
          productId: unlockProductId,
          proof: 'old-token',
        ).toJson(),
      };
      verifier.fail = true;
      await start();
      expect(controller.value.unlocked, isTrue);
      verifier.fail = false;
      verifier.result = const ReceiptVerification(false, 'revoked');
      await controller.refresh();
      expect(controller.value.unlocked, isFalse);
      expect(storage.data['active'], isFalse);
    },
  );
  test(
    'slow revocation of an old receipt cannot erase a newer purchase',
    () async {
      final oldResult = Completer<ReceiptVerification>();
      storage.data = {
        'active': true,
        'receipt': const StoreReceipt(
          store: 'google_play',
          productId: unlockProductId,
          proof: 'old-token',
        ).toJson(),
      };
      verifier.check = (receipt) async => receipt.proof == 'old-token'
          ? await oldResult.future
          : const ReceiptVerification(true, 'verified');
      controller = PurchaseController(store, verifier, storage);
      await controller.ready;
      await Future<void>.delayed(Duration.zero);
      store.emit(StorePurchaseStatus.restored, proof: 'new-token');
      await controller.flushEvents();
      oldResult.complete(const ReceiptVerification(false, 'revoked'));
      await controller.initialized;
      expect(controller.value.unlocked, isTrue);
      expect((storage.data['receipt'] as Map)['purchaseToken'], 'new-token');
    },
  );
}
