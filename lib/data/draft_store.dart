import 'package:shared_preferences/shared_preferences.dart';

/// Черновики на диске.
///
/// Ключ содержит имя пользователя и канал: `u/<user>/draft/<channel>`, поэтому
/// у каждого пользователя и чата свой черновик. Это не секреты, поэтому хватает
/// обычных настроек. Очередь исходящих хранится в `AccountStore`.
class DraftStore {
  DraftStore(this._prefs);

  final SharedPreferences _prefs;

  static String _userPrefix(String user) => 'u/${Uri.encodeComponent(user)}/';

  static String _key(String user, String kind, String channel) =>
      '${_userPrefix(user)}$kind/${Uri.encodeComponent(channel)}';

  String draft(String user, String channel) =>
      _prefs.getString(_key(user, 'draft', channel)) ?? '';

  Future<void> saveDraft(String user, String channel, String text) {
    final key = _key(user, 'draft', channel);
    return text.isEmpty ? _prefs.remove(key) : _prefs.setString(key, text);
  }

  /// Удаляет все локальные данные пользователя (при выходе).
  Future<void> clearUser(String user) async {
    final prefix = _userPrefix(user);
    for (final key in _prefs.getKeys().where((k) => k.startsWith(prefix))) {
      await _prefs.remove(key);
    }
  }
}
