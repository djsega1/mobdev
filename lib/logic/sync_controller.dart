import 'dart:async';

import '../platform/network_status.dart';
import 'channels_cubit.dart';
import 'messages_cubit.dart';
import 'outbox_cubit.dart';

/// Проверка сервера, пока приложение на экране.
///
/// - раз в [interval] (по умолчанию 30 с) и сразу при возвращении в приложение;
/// - сразу после восстановления сети;
/// - проверка обновляет список каналов, отслеживаемые каналы и открытый чат,
///   затем запускает очередь отправки.
///
/// Проверки не накладываются: вызов во время проверки получает текущую.
class SyncController {
  SyncController({
    required this._channels,
    required this._messages,
    required this._outbox,
    required this._network,
    required this._openChannel,
    this.interval = const Duration(seconds: 30),
  });

  final ChannelsCubit _channels;
  final MessagesCubit _messages;
  final OutboxCubit _outbox;
  final NetworkStatus _network;
  final String? Function() _openChannel;

  /// null — без таймера (тесты вызывают [checkNow] сами).
  final Duration? interval;

  /// Сколько каналов обновлять одновременно.
  static const parallelRequests = 4;

  Timer? _timer;
  StreamSubscription<bool>? _networkSub;
  bool _online = true;
  bool _active = false;
  bool _disposed = false;
  Future<void>? _check;

  void start() {
    _networkSub = _network.changes.listen(_onNetwork);
    resume();
  }

  /// Приложение снова на экране: проверяем сразу и запускаем таймер.
  void resume() {
    if (_disposed || _active) return;
    _active = true;
    if (interval case final interval?) {
      _timer = Timer.periodic(interval, (_) => checkNow());
    }
    unawaited(_messages.refreshPermission());
    unawaited(checkNow());
  }

  /// Приложение свёрнуто: проверки только пока оно активно.
  void pause() {
    _active = false;
    _timer?.cancel();
    _timer = null;
  }

  void _onNetwork(bool online) {
    final restored = online && !_online;
    _online = online;
    if (restored && _active) unawaited(checkNow());
  }

  Future<void> checkNow() => _check ??= _run().whenComplete(() {
    _check = null;
  });

  Future<void> _run() async {
    if (_disposed) return;
    _outbox.kick();
    await _channels.refresh();
    if (_disposed) return;
    final channels = {
      ..._messages.trackedChannels(_channels.state.channels),
      ?_openChannel(),
    }.toList();
    // Небольшими порциями, чтобы не открыть десятки соединений разом.
    for (var i = 0; i < channels.length; i += parallelRequests) {
      if (_disposed) return;
      await Future.wait(
        channels.skip(i).take(parallelRequests).map(_messages.refresh),
      );
    }
    if (!_disposed) _outbox.kick();
  }

  void dispose() {
    _disposed = true;
    pause();
    unawaited(_networkSub?.cancel());
  }
}
