import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart' as iap;
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';

const unlockProductId = 'unlock_all_tests';

enum StorePurchaseStatus { pending, purchased, restored, canceled, error }

class StoreReceipt {
  final String store, productId, proof;
  const StoreReceipt({
    required this.store,
    required this.productId,
    required this.proof,
  });
  Map<String, dynamic> toJson() => {
    'store': store,
    'productId': productId,
    if (store == 'google_play')
      'purchaseToken': proof
    else
      'transactionId': proof,
  };
  static StoreReceipt? fromJson(Map<String, dynamic> j) {
    final store = j['store'];
    final proof = store == 'google_play'
        ? j['purchaseToken']
        : j['transactionId'];
    if (!['google_play', 'app_store'].contains(store) ||
        j['productId'] != unlockProductId ||
        proof is! String ||
        proof.isEmpty) {
      return null;
    }
    return StoreReceipt(
      store: store as String,
      productId: unlockProductId,
      proof: proof,
    );
  }

  String get key => '$store:$proof';
}

class StorePurchase {
  final String productId;
  final StorePurchaseStatus status;
  final StoreReceipt? receipt;
  final bool needsCompletion;
  final Object? native;
  const StorePurchase({
    required this.productId,
    required this.status,
    this.receipt,
    this.needsCompletion = false,
    this.native,
  });
}

class StoreCatalog {
  final bool available;
  final String? price;
  const StoreCatalog({required this.available, this.price});
}

abstract class StoreGateway {
  String get store;
  Stream<List<StorePurchase>> get updates;
  Future<StoreCatalog> catalog();
  Future<bool> buy();
  Future<void> restore();
  Future<void> complete(StorePurchase purchase);
}

final storeGatewayProvider = Provider<StoreGateway>(
  (ref) => NativeStoreGateway(),
);

class NativeStoreGateway implements StoreGateway {
  iap.ProductDetails? _product;
  @override
  String get store => !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? 'google_play'
      : !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
      ? 'app_store'
      : 'unsupported';
  @override
  Stream<List<StorePurchase>> get updates => store == 'unsupported'
      ? const Stream.empty()
      : iap.InAppPurchase.instance.purchaseStream.map(
          (events) => events
              .map(
                (p) => StorePurchase(
                  productId: p.productID,
                  status: switch (p.status) {
                    iap.PurchaseStatus.pending => StorePurchaseStatus.pending,
                    iap.PurchaseStatus.purchased =>
                      StorePurchaseStatus.purchased,
                    iap.PurchaseStatus.restored => StorePurchaseStatus.restored,
                    iap.PurchaseStatus.canceled => StorePurchaseStatus.canceled,
                    iap.PurchaseStatus.error => StorePurchaseStatus.error,
                  },
                  receipt: StoreReceipt(
                    store: store,
                    productId: p.productID,
                    proof: store == 'google_play'
                        ? p.verificationData.serverVerificationData
                        : p.purchaseID ?? '',
                  ),
                  needsCompletion: p.pendingCompletePurchase,
                  native: p,
                ),
              )
              .toList(),
        );
  @override
  Future<StoreCatalog> catalog() async {
    if (store == 'unsupported' ||
        !await iap.InAppPurchase.instance.isAvailable()) {
      return const StoreCatalog(available: false);
    }
    final result = await iap.InAppPurchase.instance.queryProductDetails({
      unlockProductId,
    });
    if (result.error != null) {
      throw StateError('The store could not load this product.');
    }
    _product = result.productDetails
        .where((p) => p.id == unlockProductId)
        .firstOrNull;
    return StoreCatalog(available: true, price: _product?.price);
  }

  @override
  Future<bool> buy() async {
    if (_product == null) throw StateError('The store product is unavailable.');
    return iap.InAppPurchase.instance.buyNonConsumable(
      purchaseParam: iap.PurchaseParam(productDetails: _product!),
    );
  }

  @override
  Future<void> restore() => iap.InAppPurchase.instance.restorePurchases();
  @override
  Future<void> complete(StorePurchase purchase) async {
    final details = purchase.native! as iap.PurchaseDetails;
    final platform = InAppPurchasePlatform.instance;
    if (platform is InAppPurchaseAndroidPlatform) {
      // The generic API hides Android's BillingResult. A returned error must
      // remain retryable rather than being remembered as acknowledged.
      final result = await platform.completePurchase(details);
      if (result.responseCode != BillingResponse.ok) {
        throw StateError('The store did not acknowledge this purchase.');
      }
    } else {
      await iap.InAppPurchase.instance.completePurchase(details);
    }
  }
}
