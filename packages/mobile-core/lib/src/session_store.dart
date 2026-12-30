import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Keeps the refresh token in storage encrypted by the Android Keystore. Login uses it from Phase 3.
class SessionStore {
  const SessionStore([this._storage = const FlutterSecureStorage()]);

  static const _key = 'refresh_token';
  final FlutterSecureStorage _storage;

  Future<String?> read() => _storage.read(key: _key);

  Future<void> save(String refreshToken) => _storage.write(key: _key, value: refreshToken);

  Future<void> clear() => _storage.delete(key: _key);
}
