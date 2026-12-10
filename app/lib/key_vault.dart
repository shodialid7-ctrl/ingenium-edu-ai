import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'ai_engine.dart';

class KeyVault {
  static const _storage = FlutterSecureStorage();
  static String _name(AiProvider provider) {
    if (provider == AiProvider.offline || provider == AiProvider.local) {
      throw ArgumentError('Only cloud providers use stored keys');
    }
    return 'ingenium.cloud.v1.${provider.name}';
  }
  static Future<String?> read(AiProvider provider) =>
      _storage.read(key: _name(provider));
  static Future<void> save(AiProvider provider, String key) {
    final value = key.trim();
    if (value.isEmpty || value.length > 4096 || value.contains(RegExp(r'\s'))) {
      throw ArgumentError('Invalid key');
    }
    return _storage.write(key: _name(provider), value: value);
  }
  static Future<void> remove(AiProvider provider) =>
      _storage.delete(key: _name(provider));
}
