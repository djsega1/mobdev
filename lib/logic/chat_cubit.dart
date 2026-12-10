import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/api_exceptions.dart';
import '../data/chat_api.dart';
import '../data/chat_repository.dart';
import '../data/draft_store.dart';
import '../data/models.dart';

enum ChatStatus { loading, ready, error }

class ChatState {
  const ChatState({
    required this.channel,
    this.status = ChatStatus.loading,
    this.error,
    this.messages = const [],
    this.confirmedIds = const {},
    this.outgoing = const [],
    this.hasMore = true,
    this.loadingOlder = false,
    this.olderError,
    this.draft = '',
  });

  final String channel;
  final ChatStatus status;

  /// Ошибка первой загрузки (status == error).
  final ApiException? error;

  /// Сообщения сервера по возрастанию id, без повторов.
  final List<Message> messages;

  /// id сообщений, отправленных в этой сессии и подтверждённых сервером.
  final Set<int> confirmedIds;

  /// Ещё не связанные с сервером исходящие сообщения (показываются после [messages]).
  final List<OutgoingMessage> outgoing;

  /// Есть ли ещё более старые сообщения.
  final bool hasMore;
  final bool loadingOlder;

  /// Ошибка подгрузки старых сообщений. Уже загруженные остаются на экране.
  final ApiException? olderError;

  final String draft;

  bool get isSending => outgoing.any((m) => m.status == OutgoingStatus.sending);

  bool get canSend => draft.trim().isNotEmpty && !isSending;

  ChatState copyWith({
    ChatStatus? status,
    ApiException? Function()? error,
    List<Message>? messages,
    Set<int>? confirmedIds,
    List<OutgoingMessage>? outgoing,
    bool? hasMore,
    bool? loadingOlder,
    ApiException? Function()? olderError,
    String? draft,
  }) => ChatState(
    channel: channel,
    status: status ?? this.status,
    error: error != null ? error() : this.error,
    messages: messages ?? this.messages,
    confirmedIds: confirmedIds ?? this.confirmedIds,
    outgoing: outgoing ?? this.outgoing,
    hasMore: hasMore ?? this.hasMore,
    loadingOlder: loadingOlder ?? this.loadingOlder,
    olderError: olderError != null ? olderError() : this.olderError,
    draft: draft ?? this.draft,
  );
}

/// Состояние одного канала: история, черновик, исходящие.
///
/// Для каждого канала свой экземпляр, поэтому ответ от другого канала
/// физически не может попасть в этот.
class ChatCubit extends Cubit<ChatState> {
  ChatCubit({
    required String channel,
    required this._repository,
    required this._drafts,
  }) : super(_initialState(channel, _repository.user, _drafts));

  final ChatRepository _repository;
  final DraftStore _drafts;

  /// Самый новый id, полученный подряд с сервера. От него идёт обновление.
  /// Локально подтверждённое сообщение может быть новее чужих, которых мы ещё не видели,
  /// поэтому от него отсчитывать нельзя.
  int? _newestFetchedId;
  int _loadGeneration = 0;
  bool _refreshing = false;
  int _localCounter = 0;

  /// Положение прокрутки (расстояние от последнего сообщения). Переживает поворот,
  /// потому что Cubit живёт выше переключения портрет/ландшафт.
  double scrollOffset = 0;

  String get _user => _repository.user;

  static ChatState _initialState(
    String channel,
    String user,
    DraftStore drafts,
  ) => ChatState(
    channel: channel,
    draft: drafts.draft(user, channel),
    // После перезапуска результат прошлой отправки неизвестен.
    outgoing: [
      for (final item in drafts.outbox(user, channel))
        OutgoingMessage(
          localId: item.localId,
          text: item.text,
          status: OutgoingStatus.uncertain,
        ),
    ],
  );

  // ---------- История ----------

  /// Первая страница (последние сообщения) или повтор после ошибки.
  Future<void> load() async {
    final generation = ++_loadGeneration;
    emit(state.copyWith(status: ChatStatus.loading, error: () => null));
    try {
      final page = await _repository.messages(
        state.channel,
        lastKnownId: ChatApi.newestId,
        reverse: true,
      );
      if (isClosed || generation != _loadGeneration) return;
      final merged = _merge(state.messages, page);
      _newestFetchedId = merged.isEmpty ? null : merged.last.id;
      emit(
        _linkOutgoing(
          state.copyWith(
            status: ChatStatus.ready,
            messages: merged,
            hasMore: page.length >= ChatApi.pageSize,
          ),
        ),
      );
    } on SessionClosedException {
      return;
    } on ApiException catch (e) {
      if (isClosed || generation != _loadGeneration) return;
      emit(state.copyWith(status: ChatStatus.error, error: () => e));
    }
  }

  /// Подгрузка более старых сообщений (прокрутка к началу или кнопка).
  Future<void> loadOlder() async {
    if (state.status != ChatStatus.ready ||
        state.loadingOlder ||
        !state.hasMore ||
        state.messages.isEmpty) {
      return;
    }
    emit(state.copyWith(loadingOlder: true, olderError: () => null));
    try {
      final page = await _repository.messages(
        state.channel,
        lastKnownId: state.messages.first.id,
        reverse: true,
      );
      if (isClosed) return;
      emit(
        state.copyWith(
          messages: _merge(state.messages, page),
          hasMore: page.length >= ChatApi.pageSize,
          loadingOlder: false,
        ),
      );
    } on SessionClosedException {
      return;
    } on ApiException catch (e) {
      if (isClosed) return;
      emit(state.copyWith(loadingOlder: false, olderError: () => e));
    }
  }

  /// Новые сообщения (обновление пользователем или после отправки).
  /// При ошибке загруженное остаётся, ошибка возвращается вызывающему.
  Future<ApiException?> refresh() async {
    if (state.status != ChatStatus.ready) {
      await load();
      return state.error;
    }
    final from = _newestFetchedId;
    if (from == null) {
      await load();
      return state.error;
    }
    if (_refreshing) return null;
    _refreshing = true;
    try {
      var lastKnown = from;
      // Не больше нескольких страниц за раз, каждая — до 20 сообщений.
      for (var i = 0; i < 5; i++) {
        final page = await _repository.messages(
          state.channel,
          lastKnownId: lastKnown,
          reverse: false,
        );
        if (isClosed) return null;
        if (page.isEmpty) break;
        final merged = _merge(state.messages, page);
        lastKnown = page.map((m) => m.id).reduce((a, b) => a > b ? a : b);
        _newestFetchedId = lastKnown;
        emit(_linkOutgoing(state.copyWith(messages: merged)));
        if (page.length < ChatApi.pageSize) break;
      }
      return null;
    } on SessionClosedException {
      return null;
    } on ApiException catch (e) {
      return e;
    } finally {
      _refreshing = false;
    }
  }

  // ---------- Черновик ----------

  void updateDraft(String text) {
    if (text == state.draft) return;
    emit(state.copyWith(draft: text));
    _drafts.saveDraft(_user, state.channel, text);
  }

  // ---------- Отправка ----------

  Future<void> send() async {
    if (!state.canSend) return;
    final item = OutgoingMessage(
      localId: '${DateTime.now().microsecondsSinceEpoch}-${_localCounter++}',
      text: state.draft,
      status: OutgoingStatus.sending,
      sentAfterId: _newestKnownId,
    );
    final outgoing = [...state.outgoing, item];
    // Состояние меняется синхронно: повторное нажатие уже увидит isSending.
    emit(state.copyWith(outgoing: outgoing, draft: ''));
    // На диске сначала текст попадает в «исходящие», потом очищается черновик:
    // если приложение закроется во время отправки, текст не пропадёт.
    final channel = state.channel;
    await _saveOutbox(outgoing);
    await _drafts.saveDraft(_user, channel, '');
    await _deliver(item);
  }

  /// Ручной повтор. Интерфейс заранее предупреждает, что сообщение могло дойти.
  Future<void> retry(String localId) async {
    if (state.isSending) return;
    final item = _find(localId);
    if (item == null || item.status != OutgoingStatus.uncertain) return;
    final updated = item.copyWith(
      status: OutgoingStatus.sending,
      sentAfterId: item.sentAfterId ?? _newestKnownId,
    );
    // Тот же элемент обновляется на месте, новой копии не появляется.
    emit(state.copyWith(outgoing: _replace(updated)));
    await _deliver(updated);
  }

  /// Убирает неподтверждённое сообщение и возвращает его текст в редактор.
  Future<void> returnToEditor(String localId) async {
    final item = _find(localId);
    if (item == null || item.status != OutgoingStatus.uncertain) return;
    final draft = state.draft.isEmpty
        ? item.text
        : '${item.text}\n${state.draft}';
    final outgoing = [...state.outgoing]
      ..removeWhere((m) => m.localId == localId);
    emit(state.copyWith(outgoing: outgoing, draft: draft));
    await _drafts.saveDraft(_user, state.channel, draft);
    await _saveOutbox(outgoing);
  }

  Future<void> _deliver(OutgoingMessage item) async {
    final int? serverId;
    try {
      serverId = await _repository.sendText(state.channel, item.text);
    } on SessionClosedException {
      return;
    } on ApiException {
      // Без идемпотентности повторять автоматически нельзя: показываем
      // неопределённый результат, текст остаётся в «исходящих».
      if (!isClosed) {
        emit(
          state.copyWith(
            outgoing: _replace(item.copyWith(status: OutgoingStatus.uncertain)),
          ),
        );
      }
      return;
    }
    if (isClosed) return;

    final outgoing = [...state.outgoing];
    if (serverId != null) {
      // Связываем с серверным id: при обновлении истории дубля не будет.
      outgoing.removeWhere((m) => m.localId == item.localId);
      final message = Message(
        id: serverId,
        from: _user,
        channel: state.channel,
        content: TextContent(item.text),
        time: DateTime.now(),
      );
      emit(
        state.copyWith(
          outgoing: outgoing,
          messages: _merge(state.messages, [message]),
          confirmedIds: {...state.confirmedIds, serverId},
        ),
      );
    } else {
      // id неизвестен: ждём, пока сообщение придёт с обновлением истории.
      final index = outgoing.indexWhere((m) => m.localId == item.localId);
      if (index >= 0) {
        outgoing[index] = item.copyWith(status: OutgoingStatus.sent);
      }
      emit(state.copyWith(outgoing: outgoing));
    }
    await _saveOutbox(state.outgoing);
    // Заодно подтягиваем сообщения, пришедшие от других, и серверную копию.
    await refresh();
  }

  /// Отправленные без id сообщения связываются с первой подходящей серверной копией:
  /// тот же автор и текст, новее момента отправки, ещё ни с чем не связана.
  ChatState _linkOutgoing(ChatState s) {
    if (!s.outgoing.any((m) => m.status == OutgoingStatus.sent)) return s;
    final confirmed = {...s.confirmedIds};
    final outgoing = <OutgoingMessage>[];
    for (final item in s.outgoing) {
      if (item.status != OutgoingStatus.sent) {
        outgoing.add(item);
        continue;
      }
      final match = s.messages.where(
        (m) =>
            m.from == _user &&
            m.id > (item.sentAfterId ?? 0) &&
            !confirmed.contains(m.id) &&
            m.content is TextContent &&
            (m.content as TextContent).text == item.text,
      );
      if (match.isEmpty) {
        outgoing.add(item);
      } else {
        confirmed.add(match.first.id);
      }
    }
    return s.copyWith(outgoing: outgoing, confirmedIds: confirmed);
  }

  int? get _newestKnownId =>
      state.messages.isEmpty ? null : state.messages.last.id;

  OutgoingMessage? _find(String localId) {
    for (final m in state.outgoing) {
      if (m.localId == localId) return m;
    }
    return null;
  }

  List<OutgoingMessage> _replace(OutgoingMessage item) => [
    for (final m in state.outgoing) m.localId == item.localId ? item : m,
  ];

  /// В «исходящих» на диске — всё, что сервер ещё не подтвердил.
  Future<void> _saveOutbox(List<OutgoingMessage> outgoing) =>
      _drafts.saveOutbox(_user, state.channel, [
        for (final m in outgoing)
          if (m.status != OutgoingStatus.sent)
            StoredOutgoing(m.localId, m.text),
      ]);

  /// Объединяет списки по id: без повторов, по возрастанию.
  static List<Message> _merge(List<Message> current, List<Message> incoming) {
    final byId = <int, Message>{for (final m in current) m.id: m};
    for (final m in incoming) {
      byId[m.id] = m;
    }
    return byId.values.toList()..sort((a, b) => a.id.compareTo(b.id));
  }
}
