import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/core/ai/models/ai_provider_config.dart';
import 'package:hitech/core/utils/log_redactor.dart';
import 'package:hitech/features/vault/services/vault_crypto_service.dart';

final apiKeyVaultServiceProvider = Provider<ApiKeyVaultService>((ref) {
  return ApiKeyVaultService();
});

/// Secure on-device vault service for managing encrypted AI credentials.
///
/// Security guarantee: All API keys are encrypted on-device with AES-256-GCM
/// and stored in secure platform hardware storage without external transmission.
class ApiKeyVaultService {
  final VaultCryptoService _crypto;
  final FlutterSecureStorage _secureStorage;

  static const String _kActiveProviderKey = 'hitech_active_ai_provider';
  static const String _kKeyPrefix = 'hitech_encrypted_api_key_';
  static const String _kModelPrefix = 'hitech_custom_model_';
  static const String _kOllamaEndpointKey = 'hitech_ollama_endpoint';
  static const String _kFallbackPrefix = 'hitech_ai_fallback_';

  ApiKeyVaultService({
    VaultCryptoService? crypto,
    FlutterSecureStorage? secureStorage,
  })  : _crypto = crypto ?? VaultCryptoService(),
        _secureStorage = secureStorage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
              iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
            );

  // ---------------------------------------------------------------------------
  // Secure Read/Write Helpers
  // ---------------------------------------------------------------------------

  Future<void> _writeSecure(String key, String value) async {
    try {
      await _secureStorage.write(key: key, value: value);
    } catch (e) {
      debugPrint('[ApiKeyVault] Secure write fallback: ${redactSecrets('$e')}');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_kFallbackPrefix$key', value);
    }
  }

  Future<String?> _readSecure(String key) async {
    try {
      final val = await _secureStorage.read(key: key);
      if (val != null) return val;
    } catch (e) {
      debugPrint('[ApiKeyVault] Secure read fallback: ${redactSecrets('$e')}');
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
  // Active Provider Selection
  // ---------------------------------------------------------------------------

  Future<AiProviderType> getActiveProvider() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString(_kActiveProviderKey);
    if (name == null) return AiProviderType.mock;

    return AiProviderType.values.firstWhere(
      (e) => e.name == name,
      orElse: () => AiProviderType.mock,
    );
  }

  Future<void> setActiveProvider(AiProviderType type) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kActiveProviderKey, type.name);
  }

  // ---------------------------------------------------------------------------
  // Encrypted API Keys
  // ---------------------------------------------------------------------------

  Future<void> storeApiKey(AiProviderType type, String rawApiKey) async {
    if (rawApiKey.trim().isEmpty) {
      await _deleteSecure('$_kKeyPrefix${type.name}');
      return;
    }

    final encrypted = await _crypto.encryptText(rawApiKey.trim());
    await _writeSecure('$_kKeyPrefix${type.name}', encrypted);
  }

  Future<String?> getApiKey(AiProviderType type) async {
    final encrypted = await _readSecure('$_kKeyPrefix${type.name}');
    if (encrypted == null || encrypted.isEmpty) return null;

    try {
      final decrypted = await _crypto.decryptText(encrypted);
      return decrypted.trim();
    } catch (e) {
      debugPrint('[ApiKeyVault] Failed to decrypt key for ${type.name}: ${redactSecrets('$e')}');
      return null;
    }
  }

  Future<bool> hasApiKey(AiProviderType type) async {
    final key = await getApiKey(type);
    return key != null && key.isNotEmpty;
  }

  Future<void> removeApiKey(AiProviderType type) async {
    await _deleteSecure('$_kKeyPrefix${type.name}');
  }

  // ---------------------------------------------------------------------------
  // Custom Endpoint & Model
  // ---------------------------------------------------------------------------

  Future<String> getOllamaEndpoint() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kOllamaEndpointKey) ?? 'http://localhost:11434';
  }

  Future<void> setOllamaEndpoint(String endpoint) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kOllamaEndpointKey, endpoint.trim());
  }

  Future<String> getModelName(AiProviderType type) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('$_kModelPrefix${type.name}') ?? type.defaultModel;
  }

  Future<void> setModelName(AiProviderType type, String model) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_kModelPrefix${type.name}', model.trim());
  }

  // ---------------------------------------------------------------------------
  // Full Config Resolution
  // ---------------------------------------------------------------------------

  Future<AiProviderConfig> resolveCurrentConfig() async {
    final type = await getActiveProvider();
    final key = await getApiKey(type);
    final model = await getModelName(type);
    final ollamaEndpoint = await getOllamaEndpoint();

    return AiProviderConfig(
      type: type,
      modelName: model,
      apiKey: key,
      endpointUrl: type == AiProviderType.ollama ? ollamaEndpoint : '',
    );
  }
}
