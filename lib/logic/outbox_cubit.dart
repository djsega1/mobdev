import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/account_store.dart';
import '../data/api_exceptions.dart';
import '../data/chat_repository.dart';
import '../data/models.dart';
import '../platform/network_status.dart';
import 'messages_cubit.dart';

class OutboxState {
  const OutboxState({this.items = const []});

  /// Все исходящие аккаунта в порядке добавления.
  final List<QueuedMessage> items;

  List<QueuedMessage> forChannel(String channel) => [
    for (final m in items)
      if (m.channel == channel) m,
  ];
}

/// Очередь исходящих сообщений аккаунта.
///
/// - хранится в `queue.json` аккаунта и переживает перезапуск;
/// - в каждом канале сообщения уходят по одному в порядке добавления,
///   каналы друг друга не ждут;
/// - статус «Отправляется» записывается на диск до запроса, поэтому после
///   падения посреди запроса сообщение восстанавливается как «Не удалось
///   подтвердить отправку»;
/// - такое сообщение (и отказ сервера) останавливает очередь своего канала,
///   пока пользователь не повторит отправку или не уберёт его.
class OutboxCubit extends Cubit<OutboxState> {
  OutboxCubit({
    required this._repository,
    required this._store,
    required this._messages,
    required this._network,
  }) : super(const OutboxState()) {
    _ready = _init();
  }

  final ChatRepository _repository;
  final AccountStore _store;
  final MessagesCubit _messages;
  final NetworkStatus _network;

  late final Future<void> _ready;

  /// Источник истины. Сохраняется на диск и после закрытия Cubit:
  /// ответ на запрос, отправленный до 401, всё равно нужно записать.
  List<QueuedMessage> _items = const [];
  final Set<String> _draining = {};
  final Set<String> _kickedWhileDraining = {};
  int _counter = 0;

  Future<void> get ready => _ready;

  Future<void> _init() async {
    final saved = await _store.loadQueue();
    if (isClosed) return;
    // Приложение закрылось во время запроса: сервер мог сообщение принять.
    final restored = [
      for (final m in saved)
        m.status == QueueStatus.sending
            ? m.copyWith(status: QueueStatus.uncertain)
            : m,
    ];
    _set(restored);
    if (saved.any((m) => m.status == QueueStatus.sending)) await _save();
    kick();
  }

  /// Ставит сообщение в очередь: сразу видно в переписке, уходит, когда
  /// будет связь и дойдёт очередь канала.
  Future<void> enqueue(String channel, String text) async {
    await _ready;
    if (isClosed) return;
    final item = QueuedMessage(
      localId: '${DateTime.now().microsecondsSinceEpoch}-${_counter++}',
      channel: channel,
      text: text,
      status: QueueStatus.queued,
    );
    _set([..._items, item]);
    await _save();
    kick();
  }

  /// Изменить можно, пока отправка не началась. false — уже поздно.
  Future<bool> edit(String localId, String text) async {
    final item = _find(localId);
    if (item == null || item.status != QueueStatus.queued) return false;
    if (text.trim().isEmpty) return false;
    _replace(item.copyWith(text: text));
    await _save();
    return true;
  }

  /// Отменяет сообщение из очереди или убирает неподтверждённое. С сервера
  /// ничего не удаляется: если он сообщение принял, оно останется в истории.
  Future<bool> remove(String localId) async {
    final item = _find(localId);
    if (item == null || item.started) return false;
    _set([
      for (final m in _items)
        if (m.localId != localId) m,
    ]);
    await _save();
    kick();
    return true;
  }

  /// Ручной повтор неподтверждённого или отклонённого сообщения.
  /// Интерфейс заранее предупреждает о возможном дубле.
  Future<void> retry(String localId) async {
    final item = _find(localId);
    if (item == null ||
        (item.status != QueueStatus.uncertain &&
            item.status != QueueStatus.failed)) {
      return;
    }
    _replace(item.copyWith(status: QueueStatus.queued));
    await _save();
    kick();
  }

  /// Запускает отправку во всех каналах, где голова очереди ждёт.
  void kick() {
    if (isClosed) return;
    for (final channel in {for (final m in _items) m.channel}) {
      unawaited(_drain(channel));
    }
  }

  Future<void> _drain(String channel) async {
    if (!_draining.add(channel)) {
      // Проход уже идёт, но мог как раз решить остановиться: пусть повторит.
      _kickedWhileDraining.add(channel);
      return;
    }
    var delivered = false;
    try {
      while (!isClosed && !_repository.isClosed) {
        final head = _head(channel);
        if (head == null || head.status != QueueStatus.queued) break;
        if (!await _network.isOnline()) break;
        // Пока проверяли сеть, сообщение могли изменить или отменить.
        final current = _head(channel);
        if (isClosed || _repository.isClosed) break;
        if (current == null || current.status != QueueStatus.queued) break;
        if (current.localId != head.localId) continue;

        final sending = current.copyWith(status: QueueStatus.sending);
        _replace(sending);
        await _save();
        if (!await _deliver(sending)) break;
        delivered = true;
      }
    } finally {
      _draining.remove(channel);
    }
    if (_kickedWhileDraining.remove(channel) && !isClosed) {
      unawaited(_drain(channel));
    }
    // Подтягиваем серверные копии и сообщения других, пришедшие за это время.
    if (delivered && !isClosed) unawaited(_messages.refresh(channel));
  }

  /// true — сообщение принято, можно отправлять следующее.
  Future<bool> _deliver(QueuedMessage item) async {
    final int? serverId;
    try {
      serverId = await _repository.sendText(item.channel, item.text);
    } on SessionClosedException {
      // Сессия закончилась во время запроса. На диске остаётся «Отправляется»,
      // после входа это превратится в «Не удалось подтвердить отправку».
      return false;
    } on UnauthorizedException {
      // Сервер отверг токен, сообщение не принято. Отправка продолжится
      // после повторного входа в этот аккаунт.
      await _settle(item.copyWith(status: QueueStatus.queued));
      return false;
    } on NetworkException catch (e) {
      // Соединение не установилось — сервер точно ничего не получил, ждём сети.
      // Иначе ответ потерялся: результат неизвестен, повторять сами не вправе.
      await _settle(
        item.copyWith(
          status: e.requestSent ? QueueStatus.uncertain : QueueStatus.queued,
        ),
      );
      return false;
    } on ServerException catch (e) {
      await _settle(
        item.copyWith(
          status: e.rejected ? QueueStatus.failed : QueueStatus.uncertain,
        ),
      );
      return false;
    } on ApiException {
      await _settle(item.copyWith(status: QueueStatus.uncertain));
      return false;
    }

    _set([
      for (final m in _items)
        if (m.localId != item.localId) m,
    ]);
    await _save();
    if (serverId != null) {
      await _messages.addSent(
        item.channel,
        Message(
          id: serverId,
          from: _repository.user,
          channel: item.channel,
          content: TextContent(item.text),
          time: DateTime.now(),
        ),
      );
    }
    return true;
  }

  Future<void> _settle(QueuedMessage item) async {
    _replace(item);
    await _save();
  }

  QueuedMessage? _head(String channel) {
    for (final m in _items) {
      if (m.channel == channel) return m;
    }
    return null;
  }

  QueuedMessage? _find(String localId) {
    for (final m in _items) {
      if (m.localId == localId) return m;
    }
    return null;
  }

  void _replace(QueuedMessage item) =>
      _set([for (final m in _items) m.localId == item.localId ? item : m]);

  void _set(List<QueuedMessage> items) {
    _items = items;
    if (!isClosed) emit(OutboxState(items: items));
  }

  Future<void> _save() => _store.saveQueue(_items);
}
