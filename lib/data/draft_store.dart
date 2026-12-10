import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Неотправленный текст из «исходящих»: пережил перезапуск, результат неизвестен.
class StoredOutgoing {
  const StoredOutgoing(this.localId, this.text);
  final String localId;
  final String text;
}

/// Черновики и неподтверждённые исходящие сообщения на диске.
///
/// Ключи содержат имя пользователя и канал: `u/<user>/draft/<channel>` и
/// `u/<user>/outbox/<channel>`, поэтому у каждого пользователя и чата свои данные.
/// Это не секреты, поэтому хватает обычных настроек.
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

  List<StoredOutgoing> outbox(String user, String channel) {
    final raw = _prefs.getString(_key(user, 'outbox', channel));
    if (raw == null) return const [];
    try {
      final list = jsonDecode(raw) as List;
      return [
        for (final item in list.cast<Map<String, Object?>>())
          StoredOutgoing(item['id']! as String, item['text']! as String),
      ];
    } on Object {
      return const [];
    }
  }

  Future<void> saveOutbox(
    String user,
    String channel,
    List<StoredOutgoing> items,
  ) {
    final key = _key(user, 'outbox', channel);
    if (items.isEmpty) return _prefs.remove(key);
    return _prefs.setString(
      key,
      jsonEncode([
        for (final item in items) {'id': item.localId, 'text': item.text},
      ]),
    );
  }

  /// Удаляет все локальные данные пользователя (при выходе).
  Future<void> clearUser(String user) async {
    final prefix = _userPrefix(user);
    for (final key in _prefs.getKeys().where((k) => k.startsWith(prefix))) {
      await _prefs.remove(key);
    }
  }
}
