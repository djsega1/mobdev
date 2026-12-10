import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'file_store.dart';
import 'models.dart';

/// Сохранённая история канала: непрерывный кусок от самых новых сообщений.
class CachedHistory {
  const CachedHistory({
    required this.messages,
    required this.hasMore,
    required this.newestFetchedId,
  });

  /// По возрастанию id, без повторов.
  final List<Message> messages;

  /// Есть ли на сервере сообщения старше самого старого сохранённого.
  final bool hasMore;

  /// Самый новый id, полученный с сервера подряд. От него идёт обновление.
  final int? newestFetchedId;
}

/// Отметки и настройки одного канала.
class ChannelMeta {
  const ChannelMeta({
    this.lastReadId,
    this.notifiedId = 0,
    this.muted = false,
    this.lastOpened = 0,
    this.cached = false,
  });

  /// Последнее прочитанное сообщение. null — канал ещё ни разу не загружался:
  /// при первой загрузке вся история считается прочитанной.
  final int? lastReadId;

  /// О сообщениях с id не больше этого уведомлять уже не нужно. Хранится на
  /// диске, поэтому повторная загрузка тех же сообщений не даёт уведомлений.
  final int notifiedId;

  /// Уведомления канала выключены. Счётчик непрочитанного работает.
  final bool muted;

  /// Когда пользователь последний раз открывал канал (мс). По этому времени
  /// выбираются отслеживаемые каналы и вытесняется старый кэш.
  final int lastOpened;

  /// История канала сохранена на диске.
  final bool cached;

  bool get known => lastReadId != null;

  ChannelMeta copyWith({
    int? lastReadId,
    int? notifiedId,
    bool? muted,
    int? lastOpened,
    bool? cached,
  }) => ChannelMeta(
    lastReadId: lastReadId ?? this.lastReadId,
    notifiedId: notifiedId ?? this.notifiedId,
    muted: muted ?? this.muted,
    lastOpened: lastOpened ?? this.lastOpened,
    cached: cached ?? this.cached,
  );

  Map<String, Object?> toJson() => {
    'read': ?lastReadId,
    'notified': notifiedId,
    'muted': muted,
    'opened': lastOpened,
    'cached': cached,
  };

  static ChannelMeta fromJson(Map<String, Object?> json) => ChannelMeta(
    lastReadId: json['read'] as int?,
    notifiedId: json['notified'] as int? ?? 0,
    muted: json['muted'] as bool? ?? false,
    lastOpened: json['opened'] as int? ?? 0,
    cached: json['cached'] as bool? ?? false,
  );
}

class AccountMeta {
  const AccountMeta({
    this.notificationsEnabled = false,
    this.channels = const {},
  });

  final bool notificationsEnabled;
  final Map<String, ChannelMeta> channels;
}

/// Все данные одного аккаунта на устройстве, в каталоге `accounts/<hash>/`:
///
/// - `channels.json` — список каналов;
/// - `meta.json` — прочтение, уведомления, отключённые каналы;
/// - `history/<hash>.json` — сохранённые сообщения канала;
/// - `queue.json` — очередь исходящих;
/// - `images/` — кэш картинок (см. `ImageStore`).
///
/// После [close] запись прекращается: выход из аккаунта удаляет каталог,
/// и запоздавшая запись не должна его воскресить.
class AccountStore {
  AccountStore._(this._files, this.user) : dir = accountDir(user);

  final FileStore _files;
  final String user;
  final String dir;
  bool _closed = false;

  static String accountDir(String user) => 'accounts/${hashName(user)}';

  /// Имя файла из произвольной строки: без `/`, `..` и ограничений длины.
  static String hashName(String value) =>
      sha1.convert(utf8.encode(value)).toString();

  void close() => _closed = true;

  // ---------- Список каналов ----------

  Future<List<String>?> loadChannels() async {
    final json = await _readJson('channels.json');
    return json is List ? json.whereType<String>().toList() : null;
  }

  Future<void> saveChannels(List<String> channels) =>
      _writeJson('channels.json', channels);

  // ---------- История ----------

  Future<CachedHistory?> loadHistory(String channel) async {
    final json = await _readJson(_historyPath(channel));
    if (json is! Map<String, Object?>) return null;
    final raw = json['messages'];
    if (raw is! List) return null;
    return CachedHistory(
      messages: raw.map(Message.fromJson).nonNulls.toList(),
      hasMore: json['hasMore'] as bool? ?? true,
      newestFetchedId: json['newest'] as int?,
    );
  }

  Future<void> saveHistory(String channel, CachedHistory history) =>
      _writeJson(_historyPath(channel), {
        'channel': channel,
        'hasMore': history.hasMore,
        'newest': history.newestFetchedId,
        'messages': [for (final m in history.messages) m.toJson()],
      });

  Future<void> deleteHistory(String channel) async {
    if (_closed) return;
    await _files.delete('$dir/${_historyPath(channel)}');
  }

  static String _historyPath(String channel) =>
      'history/${hashName(channel)}.json';

  // ---------- Отметки и настройки ----------

  Future<AccountMeta> loadMeta() async {
    final json = await _readJson('meta.json');
    if (json is! Map<String, Object?>) return const AccountMeta();
    final channels = json['channels'];
    return AccountMeta(
      notificationsEnabled: json['notifications'] as bool? ?? false,
      channels: {
        if (channels is Map<String, Object?>)
          for (final MapEntry(:key, :value) in channels.entries)
            if (value is Map<String, Object?>) key: ChannelMeta.fromJson(value),
      },
    );
  }

  Future<void> saveMeta(AccountMeta meta) => _writeJson('meta.json', {
    'notifications': meta.notificationsEnabled,
    'channels': {
      for (final MapEntry(:key, :value) in meta.channels.entries)
        key: value.toJson(),
    },
  });

  // ---------- Очередь исходящих ----------

  Future<List<QueuedMessage>> loadQueue() async {
    final json = await _readJson('queue.json');
    if (json is! List) return const [];
    return json.map(QueuedMessage.fromJson).nonNulls.toList();
  }

  Future<void> saveQueue(List<QueuedMessage> queue) =>
      _writeJson('queue.json', [for (final m in queue) m.toJson()]);

  // ---------- Произвольные файлы (картинки) ----------

  Future<Uint8List?> readBytes(String path) => _files.read('$dir/$path');

  Future<void> writeBytes(String path, List<int> bytes) async {
    if (_closed) return;
    await _files.write('$dir/$path', bytes);
  }

  Future<void> deleteFile(String path) async {
    if (_closed) return;
    await _files.delete('$dir/$path');
  }

  Future<Object?> readJson(String path) => _readJson(path);

  Future<void> writeJson(String path, Object value) => _writeJson(path, value);

  Future<Object?> _readJson(String path) async {
    final bytes = await _files.read('$dir/$path');
    if (bytes == null) return null;
    try {
      return jsonDecode(utf8.decode(bytes));
    } on FormatException {
      // Повреждённый файл кэша равносилен его отсутствию.
      return null;
    }
  }

  Future<void> _writeJson(String path, Object value) async {
    if (_closed) return;
    await _files.write('$dir/$path', utf8.encode(jsonEncode(value)));
  }
}

/// Открывает хранилища аккаунтов и удаляет их данные при выходе.
class AccountStorage {
  AccountStorage(this._files);

  final FileStore _files;
  final Map<String, AccountStore> _open = {};

  AccountStore open(String user) {
    _open[user]?.close();
    return _open[user] = AccountStore._(_files, user);
  }

  /// Удаляет все данные аккаунта. Открытое хранилище сначала закрывается,
  /// а начатые записи завершаются, чтобы ни одна не попала в удалённый каталог.
  Future<void> wipe(String user) async {
    _open.remove(user)?.close();
    await _files.flush();
    await _files.deleteDirectory(AccountStore.accountDir(user));
  }
}
