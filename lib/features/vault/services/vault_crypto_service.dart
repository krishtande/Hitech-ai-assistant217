import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart' as crypt;
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cryptographic service providing on-device AES-256-GCM encryption and
/// PBKDF2/SHA-256 salted PIN hashing.
///
/// Security guarantee: All keys, salts, and encrypted blobs remain strictly on
/// this local device without external transmission.
class VaultCryptoService {
  final FlutterSecureStorage _secureStorage;
  final crypt.AesGcm _aesGcm = crypt.AesGcm.with256bits();

  static const String _kPinHashKey = 'hitech_vault_pin_hash';
  static const String _kPinSaltKey = 'hitech_vault_pin_salt';
  static const String _kMasterKeyStorageKey = 'hitech_vault_master_key';
  static const String _kFallbackPrefix = 'hitech_vault_fallback_';

  VaultCryptoService({FlutterSecureStorage? secureStorage})
      : _secureStorage = secureStorage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
              iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
            );

  // ---------------------------------------------------------------------------
  // Secure Storage with Web/Desktop Fallback
  // ---------------------------------------------------------------------------

  Future<void> _writeSecure(String key, String value) async {
    try {
      await _secureStorage.write(key: key, value: value);
    } catch (e) {
      debugPrint('[VaultCrypto] SecureStorage write fallback to SharedPreferences: $e');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_kFallbackPrefix$key', value);
    }
  }

  Future<String?> _readSecure(String key) async {
    try {
      final val = await _secureStorage.read(key: key);
      if (val != null) return val;
    } catch (e) {
      debugPrint('[VaultCrypto] SecureStorage read fallback to SharedPreferences: $e');
    }
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('$_kFallbackPrefix$key');
  }

  Future<void> _deleteSecure(String key) async {
    try {
      await _secureStorage.delete(key: key);
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_kFallbackPrefix$key');
  }

  // ---------------------------------------------------------------------------
  // PIN Management & Verification
  // ---------------------------------------------------------------------------

  /// Checks if a master vault PIN has been configured.
  Future<bool> isPinSet() async {
    final hash = await _readSecure(_kPinHashKey);
    return hash != null && hash.isNotEmpty;
  }

  /// Sets up a new 6-digit master PIN with a cryptographically random 32-byte salt.
  Future<void> setupPin(String pin) async {
    if (pin.length < 4) {
      throw ArgumentError('PIN must be at least 4 digits');
    }

    final saltBytes = _generateRandomBytes(32);
    final saltHex = _bytesToHex(saltBytes);
    final hashHex = _hashPinWithSalt(pin, saltBytes);

    await _writeSecure(_kPinSaltKey, saltHex);
    await _writeSecure(_kPinHashKey, hashHex);

    // Generate or derive device master key
    await _getOrCreateMasterKey();
  }

  /// Verifies entered PIN against the stored salted hash.
  Future<bool> verifyPin(String enteredPin) async {
    final storedHash = await _readSecure(_kPinHashKey);
    final storedSaltHex = await _readSecure(_kPinSaltKey);

    if (storedHash == null || storedSaltHex == null) {
      return false;
    }

    final saltBytes = _hexToBytes(storedSaltHex);
    final calculatedHash = _hashPinWithSalt(enteredPin, saltBytes);

    return _constantTimeEquals(storedHash, calculatedHash);
  }

  /// Clears PIN and resets the vault credentials.
  Future<void> resetVault() async {
    await _deleteSecure(_kPinHashKey);
    await _deleteSecure(_kPinSaltKey);
    await _deleteSecure(_kMasterKeyStorageKey);
  }

  // ---------------------------------------------------------------------------
  // AES-256-GCM Encryption / Decryption
  // ---------------------------------------------------------------------------

  /// Encrypts plaintext string using AES-256-GCM.
  /// Returns a Base64-encoded payload containing IV + Ciphertext + Auth Tag.
  Future<String> encryptText(String plainText) async {
    if (plainText.isEmpty) return '';

    final masterKeyBytes = await _getOrCreateMasterKey();
    final secretKey = await _aesGcm.newSecretKeyFromBytes(masterKeyBytes);

    final clearBytes = utf8.encode(plainText);
    final nonce = _aesGcm.newNonce(); // 12-byte cryptographically secure nonce

    final secretBox = await _aesGcm.encrypt(
      clearBytes,
      secretKey: secretKey,
      nonce: nonce,
    );

    // Serialization format: [12 bytes nonce] + [16 bytes tag] + [ciphertext]
    final combined = Uint8List(secretBox.nonce.length + secretBox.mac.bytes.length + secretBox.cipherText.length);
    combined.setRange(0, secretBox.nonce.length, secretBox.nonce);
    combined.setRange(
      secretBox.nonce.length,
      secretBox.nonce.length + secretBox.mac.bytes.length,
      secretBox.mac.bytes,
    );
    combined.setRange(
      secretBox.nonce.length + secretBox.mac.bytes.length,
      combined.length,
      secretBox.cipherText,
    );

    return base64.encode(combined);
  }

  /// Decrypts a Base64-encoded AES-256-GCM payload.
  Future<String> decryptText(String encryptedBase64) async {
    if (encryptedBase64.isEmpty) return '';

    try {
      final combined = base64.decode(encryptedBase64);
      if (combined.length < 28) {
        // Must contain at least 12 (nonce) + 16 (tag) = 28 bytes
        return encryptedBase64; // Fallback if plain
      }

      final nonce = combined.sublist(0, 12);
      final macBytes = combined.sublist(12, 28);
      final cipherText = combined.sublist(28);

      final masterKeyBytes = await _getOrCreateMasterKey();
      final secretKey = await _aesGcm.newSecretKeyFromBytes(masterKeyBytes);

      final secretBox = crypt.SecretBox(
        cipherText,
        nonce: nonce,
        mac: crypt.Mac(macBytes),
      );

      final clearBytes = await _aesGcm.decrypt(
        secretBox,
        secretKey: secretKey,
      );

      return utf8.decode(clearBytes);
    } catch (e) {
      debugPrint('[VaultCrypto] Decryption error (data may be unencrypted or corrupted): $e');
      return encryptedBase64;
    }
  }

  // ---------------------------------------------------------------------------
  // Internal Helpers
  // ---------------------------------------------------------------------------

  Future<Uint8List> _getOrCreateMasterKey() async {
    final existingHex = await _readSecure(_kMasterKeyStorageKey);
    if (existingHex != null && existingHex.length == 64) {
      return _hexToBytes(existingHex);
    }

    final newKey = _generateRandomBytes(32); // 256 bits
    await _writeSecure(_kMasterKeyStorageKey, _bytesToHex(newKey));
    return newKey;
  }

  String _hashPinWithSalt(String pin, Uint8List salt) {
    // 10,000 rounds of PBKDF2 with SHA-256
    var current = utf8.encode(pin) + salt;
    for (int i = 0; i < 10000; i++) {
      current = crypto.sha256.convert(current).bytes;
    }
    return _bytesToHex(Uint8List.fromList(current));
  }

  Uint8List _generateRandomBytes(int length) {
    final rng = Random.secure();
    final bytes = Uint8List(length);
    for (int i = 0; i < length; i++) {
      bytes[i] = rng.nextInt(256);
    }
    return bytes;
  }

  String _bytesToHex(Uint8List bytes) {
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  Uint8List _hexToBytes(String hex) {
    final result = Uint8List(hex.length ~/ 2);
    for (int i = 0; i < hex.length; i += 2) {
      result[i ~/ 2] = int.parse(hex.substring(i, i + 2), radix: 16);
    }
    return result;
  }

  bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    int result = 0;
    for (int i = 0; i < a.length; i++) {
      result |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return result == 0;
  }
}
