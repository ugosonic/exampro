import 'dart:convert';
import 'dart:io';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:exampro/core/offline/question_cipher.dart';

abstract class ProgressStorage {
  Future<Map<String, dynamic>> load();
  Future<void> save(Map<String, dynamic> data);
}

class EncryptedProgressStorage implements ProgressStorage {
  final FlutterSecureStorage secure;
  final Future<Directory> Function() directory;
  final String filename;
  final String keyName;
  SecretKey? _key;
  EncryptedProgressStorage({
    this.secure = const FlutterSecureStorage(),
    Future<Directory> Function()? directory,
    this.filename = 'uk_progress_v1.enc',
    this.keyName = 'uk_progress_aes256_v1',
  }) : directory = directory ?? getApplicationSupportDirectory;
  Future<SecretKey> _getKey() async {
    if (_key != null) return _key!;
    final name = keyName;
    final saved = await secure.read(key: name);
    if (saved != null) return _key = SecretKey(base64Decode(saved));
    final key = await QuestionCipher.algorithm.newSecretKey();
    await secure.write(
      key: name,
      value: base64Encode(await key.extractBytes()),
    );
    return _key = key;
  }

  Future<File> _file() async => File('${(await directory()).path}/$filename');
  @override
  Future<Map<String, dynamic>> load() async {
    final file = await _file();
    if (!await file.exists()) return <String, dynamic>{};
    // Never silently reset a damaged or unreadable save.
    return QuestionCipher.decode(await file.readAsString(), await _getKey());
  }

  @override
  Future<void> save(Map<String, dynamic> data) async {
    final file = await _file();
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(
      await QuestionCipher.encode(data, await _getKey()),
      flush: true,
    );
    await temp.rename(file.path);
  }
}
