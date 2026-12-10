import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/account_store.dart';
import '../data/api_exceptions.dart';
import '../data/chat_repository.dart';

enum ChannelsStatus { loading, ready, error }

class ChannelsState {
  const ChannelsState({
    this.status = ChannelsStatus.loading,
    this.channels = const [],
    this.fromCache = false,
    this.refreshing = false,
    this.error,
  });

  final ChannelsStatus status;
  final List<String> channels;

  /// Список из кэша, сервер его в этой сессии ещё не подтвердил.
  final bool fromCache;
  final bool refreshing;

  /// status == error — загрузить нечего; ready — не удалось обновить,
  /// на экране сохранённый список.
  final ApiException? error;

  ChannelsState copyWith({
    ChannelsStatus? status,
    List<String>? channels,
    bool? fromCache,
    bool? refreshing,
    ApiException? Function()? error,
  }) => ChannelsState(
    status: status ?? this.status,
    channels: channels ?? this.channels,
    fromCache: fromCache ?? this.fromCache,
    refreshing: refreshing ?? this.refreshing,
    error: error != null ? error() : this.error,
  );
}

/// Список каналов: сначала из кэша, затем с сервера.
class ChannelsCubit extends Cubit<ChannelsState> {
  ChannelsCubit(this._repository, this._store) : super(const ChannelsState());

  final ChatRepository _repository;
  final AccountStore _store;
  Future<ApiException?>? _refresh;
  Future<void>? _cache;

  /// Кэш показывается сразу, обновление идёт следом.
  Future<void> load() async {
    await _loadCache();
    await refresh();
  }

  Future<void> _loadCache() => _cache ??= () async {
    final cached = await _store.loadChannels();
    if (isClosed || cached == null) return;
    if (state.status != ChannelsStatus.ready) {
      emit(
        state.copyWith(
          status: ChannelsStatus.ready,
          channels: cached,
          fromCache: true,
        ),
      );
    }
  }();

  /// Одновременно идёт не больше одного обновления. Ошибка не стирает список.
  Future<ApiException?> refresh() => _refresh ??= _doRefresh().whenComplete(() {
    _refresh = null;
  });

  Future<ApiException?> _doRefresh() async {
    // Сначала кэш: иначе ошибка сети могла бы заменить уже показанный список.
    await _loadCache();
    if (isClosed) return null;
    emit(
      state.status == ChannelsStatus.ready
          ? state.copyWith(refreshing: true)
          : const ChannelsState(status: ChannelsStatus.loading),
    );
    try {
      final channels = await _repository.channels();
      if (isClosed) return null;
      emit(ChannelsState(status: ChannelsStatus.ready, channels: channels));
      await _store.saveChannels(channels);
      return null;
    } on SessionClosedException {
      return null;
    } on ApiException catch (e) {
      if (isClosed) return e;
      emit(
        state.status == ChannelsStatus.ready
            ? state.copyWith(refreshing: false, error: () => e)
            : ChannelsState(status: ChannelsStatus.error, error: e),
      );
      return e;
    }
  }
}
