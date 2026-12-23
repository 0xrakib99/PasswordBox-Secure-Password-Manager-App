import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

/// All cryptography for PasswordBox.
///
/// - Master password -> key-encryption key (KEK) via PBKDF2-HMAC-SHA256.
/// - A random 256-bit vault key (DEK) encrypts every entry with AES-256-GCM.
/// - The DEK itself is stored only wrapped (encrypted) by the KEK, so a
///   wrong master password fails GCM authentication and unlocks nothing.
class CryptoService {
  CryptoService();

  static const int kdfIterations = 120000;
  static const int saltLength = 16;
  static const int keyLength = 32;

  final AesGcm _aes = AesGcm.with256bits();
  final Random _random = Random.secure();

  List<int> randomBytes(int length) =>
      List<int>.generate(length, (_) => _random.nextInt(256));

  Future<List<int>> deriveKey(
    String password,
    List<int> salt, {
    int iterations = kdfIterations,
  }) async {
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    final key = await pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );
    return key.extractBytes();
  }

  /// Encrypts [plain] and returns a JSON envelope string safe to store.
  Future<String> encryptToEnvelope(List<int> keyBytes, List<int> plain) async {
    final box = await _aes.encrypt(
      plain,
      secretKey: SecretKey(keyBytes),
      nonce: randomBytes(12),
    );
    return jsonEncode(<String, dynamic>{
      'v': 1,
      'alg': 'AES-256-GCM',
      'nonce': base64Encode(box.nonce),
      'ct': base64Encode(box.cipherText),
      'mac': base64Encode(box.mac.bytes),
    });
  }

  /// Decrypts an envelope produced by [encryptToEnvelope].
  /// Throws [SecretBoxAuthenticationError] on a wrong key or tampered data.
  Future<List<int>> decryptEnvelope(List<int> keyBytes, String envelope) async {
    final decoded = jsonDecode(envelope);
    if (decoded is! Map<String, dynamic> || decoded['v'] != 1) {
      throw const FormatException('Unsupported encrypted data format');
    }
    final box = SecretBox(
      base64Decode(decoded['ct'] as String),
      nonce: base64Decode(decoded['nonce'] as String),
      mac: Mac(base64Decode(decoded['mac'] as String)),
    );
    return _aes.decrypt(box, secretKey: SecretKey(keyBytes));
  }

  Future<String> encryptString(List<int> keyBytes, String plain) =>
      encryptToEnvelope(keyBytes, utf8.encode(plain));

  Future<String> decryptString(List<int> keyBytes, String envelope) async =>
      utf8.decode(await decryptEnvelope(keyBytes, envelope));
}
