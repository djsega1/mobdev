import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/account_store.dart';
import '../data/api_exceptions.dart';
import '../data/chat_api.dart';
import '../data/chat_repository.dart';
import '../data/models.dart';
import '../platform/notifier.dart';

/// История одного канала в памяти.
class ChannelHistory {
  const ChannelHistory({
    this.messages = const [],
    this.loaded = false,
    this.hasMore = true,
    this.newestFetchedId,
    this.fromCache = false,
    this.refreshing = false,
    this.refreshError,
    this.loadingOlder = false,
    this.olderError,
  });

  /// По возрастанию id, без повторов.
  final List<Message> messages;

  /// Есть данные (с сервера или из кэша). false — «Этот чат ещё не загружен».
  final bool loaded;

  final bool hasMore;

  /// Самый новый id, полученный с сервера подряд. Своё подтверждённое
  /// сообщение может быть новее чужих, которых мы ещё не видели, поэтому
  /// обновление отсчитывается от этого id, а не от последнего в списке.
  final int? newestFetchedId;

  /// На экране сохранённые данные, сервер в этой сессии их ещё не подтвердил.
  final bool fromCache;

  final bool refreshing;

  /// Последнее обновление не удалось. Загруженное остаётся на экране.
  final ApiException? refreshError;

  final bool loadingOlder;
  final ApiException? olderError;

  int? get newestId => messages.isEmpty ? null : messages.last.id;

  ChannelHistory copyWith({
    List<Message>? messages,
    bool? loaded,
    bool? hasMore,
    int? Function()? newestFetchedId,
    bool? fromCache,
    bool? refreshing,
    ApiException? Function()? refreshError,
    bool? loadingOlder,
    ApiException? Function()? olderError,
  }) => ChannelHistory(
    messages: messages ?? this.messages,
    loaded: loaded ?? this.loaded,
    hasMore: hasMore ?? this.hasMore,
    newestFetchedId: newestFetchedId != null
        ? newestFetchedId()
        : this.newestFetchedId,
    fromCache: fromCache ?? this.fromCache,
    refreshing: refreshing ?? this.refreshing,
    refreshError: refreshError != null ? refreshError() : this.refreshError,
    loadingOlder: loadingOlder ?? this.loadingOlder,
    olderError: olderError != null ? olderError() : this.olderError,
  );
}

class MessagesState {
  const MessagesState({
    this.histories = const {},
    this.channelMeta = const {},
    this.notificationsEnabled = false,
    this.notificationsPermitted = true,
    this.sentIds = const {},
  });

  final Map<String, ChannelHistory> histories;
  final Map<String, ChannelMeta> channelMeta;

  /// Пользователь включил уведомления в этом аккаунте.
  final bool notificationsEnabled;

  /// Система разрешает их показывать.
  final bool notificationsPermitted;

  /// id сообщений, отправленных с этого устройства в этой сессии.
  final Set<int> sentIds;

  ChannelHistory history(String channel) =>
      histories[channel] ?? const ChannelHistory();

  ChannelMeta metaOf(String channel) =>
      channelMeta[channel] ?? const ChannelMeta();

  /// Полученные, но не прочитанные чужие сообщения.
  int unread(String channel, String user) {
    final lastRead = metaOf(channel).lastReadId;
    if (lastRead == null) return 0;
    final messages = history(channel).messages;
    var count = 0;
    for (
      var i = messages.length - 1;
      i >= 0 && messages[i].id > lastRead;
      i--
    ) {
      if (messages[i].from != user) count++;
    }
    return count;
  }

  MessagesState copyWith({
    Map<String, ChannelHistory>? histories,
    Map<String, ChannelMeta>? channelMeta,
    bool? notificationsEnabled,
    bool? notificationsPermitted,
    Set<int>? sentIds,
  }) => MessagesState(
    histories: histories ?? this.histories,
    channelMeta: channelMeta ?? this.channelMeta,
    notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
    notificationsPermitted:
        notificationsPermitted ?? this.notificationsPermitted,
    sentIds: sentIds ?? this.sentIds,
  );
}

/// Сообщения всех каналов аккаунта: кэш, обновление, прочтение, уведомления.
///
/// Один экземпляр на сессию. Обновление одного канала в каждый момент идёт
/// только одно: повторный вызов [refresh] получает тот же Future.
class MessagesCubit extends Cubit<MessagesState> {
  MessagesCubit({
    required this._repository,
    required this._store,
    required this._notifier,
    required this._openChannel,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       super(const MessagesState()) {
    _ready = _init();
  }

  /// Сколько последних сообщений канала хранится на диске.
  static const maxCachedMessages = 300;

  /// У скольких каналов хранится история. Лишние вытесняются по давности
  /// открытия; опрашиваются те же каналы.
  static const maxCachedChannels = 30;

  /// Сколько страниц новых сообщений догружать за одно обновление.
  static const maxRefreshPages = 10;

  final ChatRepository _repository;
  final AccountStore _store;
  final Notifier _notifier;
  final String? Function() _openChannel;
  final DateTime Function() _clock;

  late final Future<void> _ready;
  final Map<String, Future<void>> _cacheLoads = {};
  final Map<String, Future<ApiException?>> _refreshes = {};

  String get _user => _repository.user;

  /// Отметки и настройки прочитаны с диска.
  Future<void> get ready => _ready;

  ChannelHistory history(String channel) => state.history(channel);

  Future<void> _init() async {
    final meta = await _store.loadMeta();
    if (isClosed) return;
    emit(
      state.copyWith(
        channelMeta: meta.channels,
        notificationsEnabled: meta.notificationsEnabled,
      ),
    );
    if (meta.notificationsEnabled) await refreshPermission();
    // Счётчики непрочитанного видны в списке сразу, ещё до первой проверки.
    for (final channel in trackedChannels(null)) {
      unawaited(ensureLoaded(channel));
    }
  }

  // ---------- История ----------

  /// Пользователь открыл канал: сразу кэш, затем обновление в фоне.
  Future<ApiException?> open(String channel) async {
    await _ready;
    if (isClosed) return null;
    _updateMeta(channel, (m) => m.copyWith(lastOpened: _now));
    unawaited(_saveMeta());
    await ensureLoaded(channel);
    return refresh(channel);
  }

  /// Читает историю канала с диска, если её ещё нет в памяти.
  Future<void> ensureLoaded(String channel) =>
      _cacheLoads[channel] ??= _loadCache(channel);

  Future<void> _loadCache(String channel) async {
    await _ready;
    if (isClosed || history(channel).loaded) return;
    if (!state.metaOf(channel).cached) return;
    final cached = await _store.loadHistory(channel);
    if (isClosed || cached == null || history(channel).loaded) return;
    _setHistory(
      channel,
      history(channel).copyWith(
        messages: _merge(history(channel).messages, cached.messages),
        loaded: true,
        hasMore: cached.hasMore,
        newestFetchedId: () => cached.newestFetchedId,
        fromCache: true,
      ),
    );
  }

  /// Новые сообщения канала (или первая страница). Ошибка не стирает данные:
  /// она сохраняется в [ChannelHistory.refreshError] и возвращается.
  Future<ApiException?> refresh(String channel) =>
      _refreshes[channel] ??= _refresh(channel).whenComplete(() {
        // Блок, а не стрелка: remove вернул бы этот же Future,
        // и whenComplete ждал бы сам себя.
        _refreshes.remove(channel);
      });

  Future<ApiException?> _refresh(String channel) async {
    await ensureLoaded(channel);
    if (isClosed) return null;
    _setHistory(channel, history(channel).copyWith(refreshing: true));
    try {
      final before = history(channel);
      final from = before.loaded ? before.newestFetchedId : null;
      var fetched = <Message>[];
      var replace = false;
      bool? hasMore;
      if (from == null) {
        fetched = await _latestPage(channel);
        hasMore = fetched.length >= ChatApi.pageSize;
      } else {
        var complete = false;
        var lastKnown = from;
        for (var i = 0; i < maxRefreshPages; i++) {
          final page = await _repository.messages(
            channel,
            lastKnownId: lastKnown,
            reverse: false,
          );
          fetched.addAll(page);
          if (page.isNotEmpty) {
            lastKnown = page.map((m) => m.id).reduce(math.max);
          }
          if (page.length < ChatApi.pageSize) {
            complete = true;
            break;
          }
        }
        if (!complete) {
          // Новых сообщений больше, чем можно догрузить за раз: кэш с ними
          // не склеить без дыры, поэтому история начинается заново с последней страницы.
          fetched = await _latestPage(channel);
          replace = true;
          hasMore = true;
        }
      }
      if (isClosed) return null;

      final current = history(channel);
      final newest = [
        if (!replace) current.newestFetchedId,
        for (final m in fetched) m.id,
      ].nonNulls.fold<int?>(null, (a, b) => a == null ? b : math.max(a, b));
      _setHistory(
        channel,
        current.copyWith(
          messages: _merge(replace ? const [] : current.messages, fetched),
          loaded: true,
          hasMore: hasMore ?? current.hasMore,
          newestFetchedId: () => newest,
          fromCache: false,
          refreshing: false,
          refreshError: () => null,
        ),
      );
      await _afterFetch(channel, fetched);
      await _persistHistory(channel);
      return null;
    } on SessionClosedException {
      return null;
    } on ApiException catch (e) {
      if (!isClosed) {
        _setHistory(
          channel,
          history(channel).copyWith(refreshing: false, refreshError: () => e),
        );
      }
      return e;
    }
  }

  Future<List<Message>> _latestPage(String channel) => _repository.messages(
    channel,
    lastKnownId: ChatApi.newestId,
    reverse: true,
  );

  /// Подгрузка более старых сообщений. Не меняет счётчик непрочитанного:
  /// старые сообщения прочитаны по определению.
  Future<void> loadOlder(String channel) async {
    final h = history(channel);
    if (!h.loaded || h.loadingOlder || !h.hasMore || h.messages.isEmpty) {
      return;
    }
    _setHistory(
      channel,
      h.copyWith(loadingOlder: true, olderError: () => null),
    );
    try {
      final page = await _repository.messages(
        channel,
        lastKnownId: h.messages.first.id,
        reverse: true,
      );
      if (isClosed) return;
      final current = history(channel);
      _setHistory(
        channel,
        current.copyWith(
          messages: _merge(current.messages, page),
          hasMore: page.length >= ChatApi.pageSize,
          loadingOlder: false,
        ),
      );
      await _persistHistory(channel);
    } on SessionClosedException {
      return;
    } on ApiException catch (e) {
      if (isClosed) return;
      _setHistory(
        channel,
        history(channel).copyWith(loadingOlder: false, olderError: () => e),
      );
    }
  }

  /// Сервер подтвердил отправку и вернул id: сообщение сразу в истории.
  /// Обновление истории принесёт ту же запись, и слияние по id не даст дубля.
  Future<void> addSent(String channel, Message message) async {
    if (isClosed) return;
    final h = history(channel);
    _setHistory(channel, h.copyWith(messages: _merge(h.messages, [message])));
    emit(state.copyWith(sentIds: {...state.sentIds, message.id}));
    if (h.loaded) await _persistHistory(channel);
  }

  // ---------- Прочтение и уведомления ----------

  /// Каналы, которые проверяются при опросе: открывавшиеся пользователем,
  /// с сохранённой историей, самые недавние. [available] — текущий список
  /// каналов сервера (null — не фильтровать).
  List<String> trackedChannels(List<String>? available) {
    final allowed = available?.toSet();
    final known =
        state.channelMeta.entries
            .where(
              (e) =>
                  e.value.known &&
                  e.value.cached &&
                  (allowed == null || allowed.contains(e.key)),
            )
            .toList()
          ..sort((a, b) => b.value.lastOpened.compareTo(a.value.lastOpened));
    return [for (final e in known.take(maxCachedChannels)) e.key];
  }

  /// Пользователь дошёл до конца загруженной переписки.
  Future<void> markRead(String channel) async {
    if (isClosed) return;
    final h = history(channel);
    final upTo = h.newestFetchedId ?? h.newestId;
    final meta = state.metaOf(channel);
    if (!h.loaded || upTo == null || !meta.known) return;
    if (meta.lastReadId! >= upTo) return;
    _updateMeta(
      channel,
      (m) => m.copyWith(
        lastReadId: upTo,
        notifiedId: math.max(m.notifiedId, upTo),
      ),
    );
    await _saveMeta();
    await _notifier.cancelChannel(_user, channel);
  }

  Future<void> setMuted(String channel, bool muted) async {
    _updateMeta(channel, (m) => m.copyWith(muted: muted));
    await _saveMeta();
    if (muted) await _notifier.cancelChannel(_user, channel);
  }

  /// Включение запрашивает системное разрешение. false — пользователь отказал;
  /// счётчики и всё остальное продолжают работать.
  Future<bool> setNotificationsEnabled(bool enabled) async {
    if (enabled) {
      final granted = await _notifier.requestPermission();
      if (isClosed) return false;
      emit(state.copyWith(notificationsPermitted: granted));
      if (!granted) return false;
    }
    emit(state.copyWith(notificationsEnabled: enabled));
    await _saveMeta();
    if (!enabled) await _notifier.cancelUser(_user);
    return true;
  }

  /// Разрешение могли отозвать в настройках системы, пока приложение было свёрнуто.
  Future<void> refreshPermission() async {
    if (!state.notificationsEnabled) return;
    final permitted = await _notifier.hasPermission();
    if (!isClosed) emit(state.copyWith(notificationsPermitted: permitted));
  }

  /// После каждой загрузки с сервера: первая загрузка канала задаёт точку
  /// отсчёта, дальше о чужих сообщениях новее неё уведомляем один раз.
  Future<void> _afterFetch(String channel, List<Message> fetched) async {
    final meta = state.metaOf(channel);
    final newest = fetched.isEmpty
        ? null
        : fetched.map((m) => m.id).reduce(math.max);
    if (!meta.known) {
      // Старая история при первой загрузке не новая и не непрочитанная.
      final base = newest ?? 0;
      _updateMeta(
        channel,
        (m) => m.copyWith(
          lastReadId: base,
          notifiedId: math.max(m.notifiedId, base),
        ),
      );
      await _saveMeta();
      return;
    }
    if (newest == null || newest <= meta.notifiedId) return;

    final fresh = fetched.any((m) => m.id > meta.notifiedId && m.from != _user);
    _updateMeta(channel, (m) => m.copyWith(notifiedId: newest));
    await _saveMeta();
    if (!fresh || isClosed) return;
    if (!state.notificationsEnabled || meta.muted) return;
    if (_openChannel() == channel) return;
    // Одно уведомление на канал с числом непрочитанных: следующее его заменит.
    await _notifier.showNewMessages(
      user: _user,
      channel: channel,
      count: state.unread(channel, _user),
    );
  }

  // ---------- Хранение ----------

  Future<void> _persistHistory(String channel) async {
    final h = history(channel);
    if (!h.loaded || isClosed) return;
    var messages = h.messages;
    var hasMore = h.hasMore;
    if (messages.length > maxCachedMessages) {
      messages = messages.sublist(messages.length - maxCachedMessages);
      hasMore = true;
    }
    await _store.saveHistory(
      channel,
      CachedHistory(
        messages: messages,
        hasMore: hasMore,
        newestFetchedId: h.newestFetchedId,
      ),
    );
    if (!state.metaOf(channel).cached && !isClosed) {
      _updateMeta(channel, (m) => m.copyWith(cached: true));
      await _evictChannels(keep: channel);
      await _saveMeta();
    }
  }

  /// Каналов с историей на диске больше лимита: удаляем историю тех, что
  /// дольше всего не открывались. Отметки прочтения остаются, поэтому
  /// вытеснение не создаст повторных уведомлений.
  Future<void> _evictChannels({required String keep}) async {
    final cached =
        state.channelMeta.entries.where((e) => e.value.cached).toList()
          ..sort((a, b) => a.value.lastOpened.compareTo(b.value.lastOpened));
    var excess = cached.length - maxCachedChannels;
    final open = _openChannel();
    for (final entry in cached) {
      if (excess <= 0) break;
      if (entry.key == keep || entry.key == open) continue;
      excess--;
      _updateMeta(entry.key, (m) => m.copyWith(cached: false));
      _cacheLoads.remove(entry.key);
      emit(state.copyWith(histories: {...state.histories}..remove(entry.key)));
      await _store.deleteHistory(entry.key);
    }
  }

  Future<void> _saveMeta() => _store.saveMeta(
    AccountMeta(
      notificationsEnabled: state.notificationsEnabled,
      channels: state.channelMeta,
    ),
  );

  void _setHistory(String channel, ChannelHistory history) {
    if (isClosed) return;
    emit(state.copyWith(histories: {...state.histories, channel: history}));
  }

  void _updateMeta(String channel, ChannelMeta Function(ChannelMeta) update) {
    if (isClosed) return;
    emit(
      state.copyWith(
        channelMeta: {
          ...state.channelMeta,
          channel: update(state.metaOf(channel)),
        },
      ),
    );
  }

  int get _now => _clock().millisecondsSinceEpoch;

  /// Объединяет списки по id: без повторов, по возрастанию.
  static List<Message> _merge(List<Message> current, List<Message> incoming) {
    final byId = <int, Message>{for (final m in current) m.id: m};
    for (final m in incoming) {
      byId[m.id] = m;
    }
    return byId.values.toList()..sort((a, b) => a.id.compareTo(b.id));
  }
}
