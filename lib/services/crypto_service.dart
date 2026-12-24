import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Encrypts passport and phone data before it is written to SQLite.
/// The AES key is stored through the platform secure-storage backend, not in SQLite.
class CryptoService {
  CryptoService._();

  static final CryptoService instance = CryptoService._();

  static const String _keyName = 'umrah_manager_local_data_key_v1';
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  static final AesGcm _cipher = AesGcm.with256bits();

  SecretKey? _secretKey;
  List<int>? _keyBytes;

  Future<void> initialize() async {
    final saved = await _secureStorage.read(key: _keyName);
    if (saved == null || saved.isEmpty) {
      final generated = await _cipher.newSecretKey();
      final bytes = await generated.extractBytes();
      await _secureStorage.write(key: _keyName, value: base64Encode(bytes));
      _secretKey = SecretKey(bytes);
      _keyBytes = bytes;
      return;
    }

    final bytes = base64Decode(saved);
    if (bytes.length != 32) {
      throw StateError('مفتاح التشفير المحلي غير صالح. لا تحذف بيانات التطبيق.');
    }
    _secretKey = SecretKey(bytes);
    _keyBytes = bytes;
  }

  Future<String> encrypt(String value) async {
    if (value.isEmpty) return '';
    final key = _secretKey;
    if (key == null) throw StateError('CryptoService لم تتم تهيئته.');

    final box = await _cipher.encrypt(utf8.encode(value), secretKey: key);
    final payload = <String, String>{
      'n': base64Encode(box.nonce),
      'c': base64Encode(box.cipherText),
      'm': base64Encode(box.mac.bytes),
    };
    return base64UrlEncode(utf8.encode(jsonEncode(payload)));
  }

  Future<String> decrypt(String encryptedValue) async {
    if (encryptedValue.isEmpty) return '';
    final key = _secretKey;
    if (key == null) throw StateError('CryptoService لم تتم تهيئته.');

    final decoded = jsonDecode(utf8.decode(base64Url.decode(encryptedValue)))
        as Map<String, dynamic>;
    final box = SecretBox(
      base64Decode(decoded['c'] as String),
      nonce: base64Decode(decoded['n'] as String),
      mac: Mac(base64Decode(decoded['m'] as String)),
    );
    final clearBytes = await _cipher.decrypt(box, secretKey: key);
    return utf8.decode(clearBytes);
  }

  /// Keyed, deterministic blind index. It enables exact lookup without
  /// storing the passport/phone value in plaintext in SQLite.
  String blindIndex(String type, String value) {
    if (value.trim().isEmpty) return '';
    final key = _keyBytes;
    if (key == null) throw StateError('CryptoService لم تتم تهيئته.');
    final normalized = switch (type) {
      'passport' => value.trim().toUpperCase().replaceAll(RegExp(r'\s+'), ''),
      'phone' => value.trim().replaceAll(RegExp(r'\s+'), ''),
      _ => value.trim().toLowerCase(),
    };
    final hmac = crypto.Hmac(crypto.sha256, key);
    return hmac.convert(utf8.encode('$type|$normalized')).toString();
  }
}
