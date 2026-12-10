import 'dart:async';
import 'dart:typed_data';

import 'package:chat_app/data/file_store.dart';
import 'package:chat_app/data/models.dart';
import 'package:chat_app/platform/network_status.dart';
import 'package:chat_app/platform/notifier.dart';

/// Файлы в памяти. Переживают «перезапуск», если передать тот же экземпляр.
class MemoryFileStore implements FileStore {
  final Map<String, Uint8List> files = {};

  @override
  Future<Uint8List?> read(String path) async => files[path];

  @override
  Future<void> write(String path, List<int> bytes) async =>
      files[path] = Uint8List.fromList(bytes);

  @override
  Future<void> delete(String path) async => files.remove(path);

  @override
  Future<void> deleteDirectory(String path) async =>
      files.removeWhere((key, _) => key.startsWith('$path/'));

  @override
  Future<void> flush() async {}
}

/// Показанное уведомление.
typedef Shown = ({String user, String channel, int count});

/// Уведомления в памяти: что показано, что убрано, что нажато.
class FakeNotifier implements Notifier {
  /// Ответ на системный запрос разрешения.
  bool grant = true;
  bool permitted = false;
  int permissionRequests = 0;

  final List<Shown> shown = [];

  /// Видимые сейчас уведомления.
  final Set<NotificationTarget> active = {};

  final _taps = StreamController<NotificationTarget>.broadcast();

  void tap(NotificationTarget target) => _taps.add(target);

  @override
  Stream<NotificationTarget> get taps => _taps.stream;

  @override
  Future<bool> hasPermission() async => permitted;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return permitted = grant;
  }

  @override
  Future<void> showNewMessages({
    required String user,
    required String channel,
    required int count,
  }) async {
    if (!permitted) return;
    shown.add((user: user, channel: channel, count: count));
    active.add(NotificationTarget(user: user, channel: channel));
  }

  @override
  Future<void> cancelChannel(String user, String channel) async =>
      active.remove(NotificationTarget(user: user, channel: channel));

  @override
  Future<void> cancelUser(String user) async =>
      active.removeWhere((t) => t.user == user);
}

/// Сеть устройства, которую тест включает и выключает.
class FakeNetwork implements NetworkStatus {
  bool _online = true;
  final _changes = StreamController<bool>.broadcast();

  bool get online => _online;

  set online(bool value) {
    if (value == _online) return;
    _online = value;
    _changes.add(value);
  }

  @override
  Future<bool> isOnline() async => _online;

  @override
  Stream<bool> get changes => _changes.stream;
}
