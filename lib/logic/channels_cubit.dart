import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/api_exceptions.dart';
import '../data/chat_repository.dart';

enum ChannelsStatus { loading, ready, error }

class ChannelsState {
  const ChannelsState({
    this.status = ChannelsStatus.loading,
    this.channels = const [],
    this.error,
  });

  final ChannelsStatus status;
  final List<String> channels;

  /// Ошибка первой загрузки (status == error).
  final ApiException? error;
}

class ChannelsCubit extends Cubit<ChannelsState> {
  ChannelsCubit(this._repository) : super(const ChannelsState());

  final ChatRepository _repository;
  bool _busy = false;

  /// Первая загрузка или повтор после ошибки.
  Future<void> load() async {
    if (_busy) return;
    _busy = true;
    emit(const ChannelsState());
    try {
      final channels = await _repository.channels();
      if (!isClosed) {
        emit(ChannelsState(status: ChannelsStatus.ready, channels: channels));
      }
    } on SessionClosedException {
      // Пользователь уже вышел.
    } on ApiException catch (e) {
      if (!isClosed) {
        emit(ChannelsState(status: ChannelsStatus.error, error: e));
      }
    } finally {
      _busy = false;
    }
  }

  /// Обновление пользователем. При ошибке список остаётся, ошибка возвращается
  /// вызывающему, чтобы показать её во всплывающем сообщении.
  Future<ApiException?> refresh() async {
    if (state.status != ChannelsStatus.ready) {
      await load();
      return state.error;
    }
    if (_busy) return null;
    _busy = true;
    try {
      final channels = await _repository.channels();
      if (!isClosed) {
        emit(ChannelsState(status: ChannelsStatus.ready, channels: channels));
      }
      return null;
    } on SessionClosedException {
      return null;
    } on ApiException catch (e) {
      return e;
    } finally {
      _busy = false;
    }
  }
}
