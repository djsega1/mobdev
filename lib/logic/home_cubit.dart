import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/chat_repository.dart';
import '../data/draft_store.dart';
import 'chat_cubit.dart';

/// Открытая картинка: путь на сервере и канал, из которого её открыли.
class OpenImage {
  const OpenImage({required this.path, required this.channel});
  final String path;
  final String channel;
}

/// Что открыто на главном экране. Навигация строится из этого состояния,
/// поэтому при повороте открытый чат и картинка не теряются.
class HomeState {
  const HomeState({this.selected, this.image});

  final String? selected;
  final OpenImage? image;
}

class HomeCubit extends Cubit<HomeState> {
  HomeCubit({required this._repository, required this._drafts})
    : super(const HomeState());

  final ChatRepository _repository;
  final DraftStore _drafts;

  /// Cubit каждого открывавшегося чата живёт до конца сессии: при возврате в чат
  /// сообщения, черновик и незавершённые отправки на месте.
  final Map<String, ChatCubit> _chats = {};

  ChatCubit chat(String channel) => _chats[channel]!;

  void select(String channel) {
    if (state.selected == channel) return;
    if (!_chats.containsKey(channel)) {
      _chats[channel] = ChatCubit(
        channel: channel,
        repository: _repository,
        drafts: _drafts,
      )..load();
    }
    emit(HomeState(selected: channel));
  }

  void closeChat() {
    if (state.selected == null) return;
    emit(const HomeState());
  }

  void openImage(String path) {
    final channel = state.selected;
    if (channel == null) return;
    emit(
      HomeState(
        selected: channel,
        image: OpenImage(path: path, channel: channel),
      ),
    );
  }

  void closeImage() {
    if (state.image == null) return;
    emit(HomeState(selected: state.image!.channel));
  }

  @override
  Future<void> close() async {
    for (final chat in _chats.values) {
      await chat.close();
    }
    _chats.clear();
    return super.close();
  }
}
