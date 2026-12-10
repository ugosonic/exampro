import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:exampro/core/config/env_loader.dart';
import 'package:exampro/core/purchases/store_gateway.dart';

class ReceiptVerification {
  final bool active;
  final String reason;
  const ReceiptVerification(this.active, this.reason);
}

abstract class ReceiptVerifier {
  Future<bool> isReady(String store);
  Future<ReceiptVerification> verify(StoreReceipt receipt);
}

final receiptVerifierProvider = Provider<ReceiptVerifier>(
  (ref) => ApiReceiptVerifier(
    Dio(
      BaseOptions(
        baseUrl: productionApiOrigin,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 20),
        headers: {'Accept': 'application/json'},
      ),
    ),
  ),
);

class ApiReceiptVerifier implements ReceiptVerifier {
  final Dio dio;
  ApiReceiptVerifier(this.dio);
  @override
  Future<bool> isReady(String store) async {
    final response = await dio.get('/billing/config');
    final j = Map<String, dynamic>.from(response.data as Map);
    return j['productId'] == unlockProductId &&
        (j['stores'] as Map?)?[store] == true;
  }

  @override
  Future<ReceiptVerification> verify(StoreReceipt receipt) async {
    final response = await dio.post('/billing/verify', data: receipt.toJson());
    final j = Map<String, dynamic>.from(response.data as Map);
    if (j['productId'] != unlockProductId ||
        j['store'] != receipt.store ||
        j['active'] is! bool) {
      throw StateError('Unexpected purchase verification response.');
    }
    return ReceiptVerification(
      j['active'] as bool,
      j['reason'] as String? ?? 'unknown',
    );
  }
}
