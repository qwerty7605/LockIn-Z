import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Keeps the user's OpenAI key locked on the phone: Android's keystore and
/// iOS's keychain encrypt it. It never goes into the database, notebook
/// files or backups.
class KeyStore {
  const KeyStore();

  static const _storage = FlutterSecureStorage();
  static const _name = 'openai_api_key';

  Future<String?> read() => _storage.read(key: _name);

  Future<void> write(String key) => _storage.write(key: _name, value: key);

  Future<void> delete() => _storage.delete(key: _name);
}
