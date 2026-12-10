import 'dart:convert';
import 'package:cryptography/cryptography.dart';

/// Authenticated encryption. A new random nonce is generated for every write.
class QuestionCipher {
  static final algorithm = AesGcm.with256bits();
  static Future<List<int>> seal(List<int> clear, SecretKey key) async =>
      (await algorithm.encrypt(clear, secretKey: key)).concatenation();
  static Future<List<int>> open(List<int> sealed, SecretKey key) =>
      algorithm.decrypt(
        SecretBox.fromConcatenation(
          sealed,
          nonceLength: algorithm.nonceLength,
          macLength: algorithm.macAlgorithm.macLength,
        ),
        secretKey: key,
      );
  static Future<String> encode(
    Map<String, dynamic> data,
    SecretKey key,
  ) async => base64Encode(await seal(utf8.encode(jsonEncode(data)), key));
  static Future<Map<String, dynamic>> decode(
    String data,
    SecretKey key,
  ) async => Map<String, dynamic>.from(
    jsonDecode(utf8.decode(await open(base64Decode(data), key))) as Map,
  );
}
