import 'package:encrypt/encrypt.dart';

class QrCrypto {
  // 32-byte key for AES-256
  static final Key _key = Key.fromUtf8('BukuTamuQR_2026_SecretKey_32Byte');
  static final Encrypter _encrypter = Encrypter(AES(_key, mode: AESMode.cbc));

  /// Encrypts [plainText] using AES-256-CBC with a random IV.
  /// Returns `<ivBase64>:<cipherBase64>`.
  static String encrypt(String plainText) {
    final iv = IV.fromSecureRandom(16);
    final encrypted = _encrypter.encrypt(plainText, iv: iv);
    return '${iv.base64}:${encrypted.base64}';
  }

  /// Decrypts `<ivBase64>:<cipherBase64>` produced by [encrypt].
  static String decrypt(String payload) {
    final parts = payload.trim().split(':');
    if (parts.length != 2) {
      throw const FormatException('Invalid encrypted QR payload format');
    }
    final iv = IV.fromBase64(parts[0]);
    final encrypted = Encrypted.fromBase64(parts[1]);
    return _encrypter.decrypt(encrypted, iv: iv);
  }
}
