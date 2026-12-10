import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/draft_store.dart';
import 'outbox_cubit.dart';

class ChatState {
  const ChatState({this.draft = ''});

  final String draft;

  bool get canSend => draft.trim().isNotEmpty;
}

/// Черновик и положение прокрутки одного канала. История живёт в
/// `MessagesCubit`, исходящие — в [OutboxCubit].
///
/// Для каждого канала свой экземпляр; он живёт до конца сессии выше
/// переключения портрет/ландшафт, поэтому поворот ничего не теряет.
class ChatCubit extends Cubit<ChatState> {
  ChatCubit({
    required this.channel,
    required this._user,
    required this._drafts,
    required this._outbox,
  }) : super(ChatState(draft: _drafts.draft(_user, channel)));

  final String channel;
  final String _user;
  final DraftStore _drafts;
  final OutboxCubit _outbox;

  /// Прокрутка списка: переживает поворот.
  double scrollOffset = 0;

  /// Пользователь у конца переписки: новые сообщения прокручивают список.
  bool atBottom = true;

  /// Граница между сообщениями «над» и «под» точкой привязки списка.
  /// Сообщения новее неё добавляются вниз и не сдвигают то, что сейчас на экране.
  int? anchorId;

  void updateDraft(String text) {
    if (text == state.draft) return;
    emit(ChatState(draft: text));
    _drafts.saveDraft(_user, channel, text);
  }

  /// Ставит текст в очередь. Без сети сообщение останется «В очереди».
  Future<void> send() async {
    final text = state.draft;
    if (text.trim().isEmpty) return;
    // Состояние меняется синхронно: второе нажатие увидит пустой черновик.
    emit(const ChatState());
    // Сначала текст попадает в очередь на диске, потом очищается черновик:
    // если приложение закроется посередине, текст не пропадёт.
    await _outbox.enqueue(channel, text);
    if (state.draft.isEmpty) await _drafts.saveDraft(_user, channel, '');
  }

  /// Убирает сообщение из очереди и возвращает его текст в редактор.
  Future<void> moveToEditor(String localId, String text) async {
    if (!await _outbox.remove(localId)) return;
    final draft = state.draft.isEmpty ? text : '$text\n${state.draft}';
    if (isClosed) return;
    emit(ChatState(draft: draft));
    await _drafts.saveDraft(_user, channel, draft);
  }
}
