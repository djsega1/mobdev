import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/draft_store.dart';
import 'chat_cubit.dart';
import 'messages_cubit.dart';
import 'outbox_cubit.dart';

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
  HomeCubit({
    required this._user,
    required this._drafts,
    required this._outbox,
    required this._messages,
  }) : super(const HomeState());

  final String _user;
  final DraftStore _drafts;
  final OutboxCubit _outbox;
  final MessagesCubit _messages;

  /// Cubit каждого открывавшегося чата живёт до конца сессии: при возврате
  /// черновик и прокрутка на месте.
  final Map<String, ChatCubit> _chats = {};

  ChatCubit chat(String channel) => _chats[channel]!;

  /// Открывает канал: кэш сразу, обновление в фоне.
  void select(String channel) {
    if (state.selected == channel && state.image == null) return;
    _chats[channel] ??= ChatCubit(
      channel: channel,
      user: _user,
      drafts: _drafts,
      outbox: _outbox,
    );
    final reopened = state.selected == channel;
    emit(HomeState(selected: channel));
    if (!reopened) unawaited(_messages.open(channel));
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
