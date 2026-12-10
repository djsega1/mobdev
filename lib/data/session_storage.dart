import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'models.dart';

/// Хранит данные для восстановления входа (имя и токен) в защищённом хранилище
/// платформы: Keychain на iOS, Android Keystore на Android. Пароль не сохраняется.
class SessionStorage {
  const SessionStorage([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;

  static const _userKey = 'session.user';
  static const _tokenKey = 'session.token';

  Future<Session?> read() async {
    try {
      final user = await _storage.read(key: _userKey);
      final token = await _storage.read(key: _tokenKey);
      if (user == null || user.isEmpty || token == null || token.isEmpty) {
        return null;
      }
      return Session(user: user, token: token);
    } on Exception {
      // Хранилище повреждено (например, после восстановления из бэкапа) — просто войти заново.
      return null;
    }
  }

  Future<void> write(Session session) async {
    await _storage.write(key: _userKey, value: session.user);
    await _storage.write(key: _tokenKey, value: session.token);
  }

  Future<void> clear() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userKey);
  }
}
