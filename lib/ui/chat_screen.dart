import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../logic/chat_cubit.dart';
import '../logic/home_cubit.dart';
import 'common.dart';
import 'message_tiles.dart';

/// Экран одного канала. Cubit берётся из [HomeCubit] и живёт дольше экрана,
/// поэтому поворот не теряет сообщения, черновик и прокрутку.
class ChatScreen extends StatelessWidget {
  const ChatScreen({super.key, required this.channel, required this.landscape});

  final String channel;

  /// В ландшафте вместо «Назад» — кнопка закрытия чата.
  final bool landscape;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cubit = context.read<HomeCubit>().chat(channel);

    return BlocProvider.value(
      value: cubit,
      child: Scaffold(
        appBar: AppBar(
          leading: landscape
              ? IconButton(
                  tooltip: l.closeChat,
                  icon: const Icon(Icons.close),
                  onPressed: context.read<HomeCubit>().closeChat,
                )
              : BackButton(onPressed: context.read<HomeCubit>().closeChat),
          title: Text(channelTitle(channel)),
          actions: [
            Builder(
              builder: (context) => IconButton(
                tooltip: l.refresh,
                icon: const Icon(Icons.refresh),
                onPressed: () => _refresh(context),
              ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          left: !landscape,
          child: Column(
            children: [
              const Expanded(child: _MessageList()),
              const Divider(height: 1),
              const _Composer(),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _refresh(BuildContext context) async {
  final error = await context.read<ChatCubit>().refresh();
  if (error != null && context.mounted) showErrorSnackBar(context, error);
}

class _MessageList extends StatefulWidget {
  const _MessageList();

  @override
  State<_MessageList> createState() => _MessageListState();
}

class _MessageListState extends State<_MessageList> {
  late final ChatCubit _cubit = context.read<ChatCubit>();
  // Список перевёрнут: смещение 0 — самое новое сообщение внизу. Подгрузка старых
  // сообщений добавляет элементы «над» видимыми, и положение просмотра не прыгает.
  late final ScrollController _scroll = ScrollController(
    initialScrollOffset: _cubit.scrollOffset,
  )..addListener(_onScroll);

  void _onScroll() {
    if (!_scroll.hasClients) return;
    _cubit.scrollOffset = _scroll.offset;
    if (_scroll.position.extentAfter < 400) _cubit.loadOlder();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<ChatCubit>().state;

    final empty = state.messages.isEmpty && state.outgoing.isEmpty;
    if (empty && state.status == ChatStatus.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (empty && state.status == ChatStatus.error) {
      return ErrorView(error: state.error!, onRetry: _cubit.load);
    }

    final count = state.messages.length + state.outgoing.length;
    return RefreshIndicator(
      onRefresh: () => _refresh(context),
      child: ListView.builder(
        controller: _scroll,
        reverse: true,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        itemCount: count + 1,
        itemBuilder: (context, index) {
          if (index == count) return _HistoryHeader(state: state, empty: empty);
          // index 0 — самый новый элемент: сначала исходящие, затем сообщения сервера.
          if (index < state.outgoing.length) {
            final item = state.outgoing[state.outgoing.length - 1 - index];
            return OutgoingTile(
              key: ValueKey('out/${item.localId}'),
              item: item,
            );
          }
          final message = state.messages[count - 1 - index];
          return MessageTile(
            key: ValueKey('msg/${message.id}'),
            message: message,
            confirmed: state.confirmedIds.contains(message.id),
          );
        },
      ),
    );
  }
}

/// Верх истории: подгрузка, ошибка подгрузки, кнопка или «Начало переписки».
class _HistoryHeader extends StatelessWidget {
  const _HistoryHeader({required this.state, required this.empty});

  final ChatState state;
  final bool empty;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final Widget child;
    if (state.status == ChatStatus.loading || state.loadingOlder) {
      child = const SizedBox.square(
        dimension: 24,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    } else if (state.status == ChatStatus.error) {
      child = _retryRow(context, apiErrorText(l, state.error!), state.status);
    } else if (state.olderError != null) {
      child = _retryRow(context, l.loadOlderFailed, state.status);
    } else if (empty) {
      child = Text(l.messagesEmpty, style: theme.textTheme.bodyMedium);
    } else if (state.hasMore) {
      child = TextButton.icon(
        onPressed: context.read<ChatCubit>().loadOlder,
        icon: const Icon(Icons.history),
        label: Text(l.loadOlder),
      );
    } else {
      child = Text(l.historyStart, style: theme.textTheme.labelMedium);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(child: child),
    );
  }

  Widget _retryRow(BuildContext context, String text, ChatStatus status) {
    final l = AppLocalizations.of(context);
    final cubit = context.read<ChatCubit>();
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        Text(
          text,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
        TextButton(
          onPressed: status == ChatStatus.error ? cubit.load : cubit.loadOlder,
          child: Text(l.retry),
        ),
      ],
    );
  }
}

/// Поле ввода. Текст живёт в Cubit (и на диске), контроллер лишь его отражает.
class _Composer extends StatefulWidget {
  const _Composer();

  @override
  State<_Composer> createState() => _ComposerState();
}

class _ComposerState extends State<_Composer> {
  late final ChatCubit _cubit = context.read<ChatCubit>();
  late final TextEditingController _text = TextEditingController(
    text: _cubit.state.draft,
  )..addListener(() => _cubit.updateDraft(_text.text));

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = context.watch<ChatCubit>().state;

    return BlocListener<ChatCubit, ChatState>(
      // Черновик поменялся не из поля (отправка, «В редактор») — обновляем поле.
      listenWhen: (prev, curr) => prev.draft != curr.draft,
      listener: (context, state) {
        if (_text.text != state.draft) {
          _text.value = TextEditingValue(
            text: state.draft,
            selection: TextSelection.collapsed(offset: state.draft.length),
          );
        }
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _text,
                minLines: 1,
                maxLines: 5,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: l.messageHint,
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 4),
            IconButton.filled(
              tooltip: l.send,
              // Пустой текст и повторное нажатие во время отправки ничего не делают.
              onPressed: state.canSend ? _cubit.send : null,
              icon: state.isSending
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send),
            ),
          ],
        ),
      ),
    );
  }
}
