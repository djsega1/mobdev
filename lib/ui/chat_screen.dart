import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api_exceptions.dart';
import '../data/chat_repository.dart';
import '../l10n/app_localizations.dart';
import '../logic/chat_cubit.dart';
import '../logic/home_cubit.dart';
import '../logic/messages_cubit.dart';
import '../logic/outbox_cubit.dart';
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
            _MuteButton(channel: channel),
            _RefreshButton(channel: channel),
          ],
        ),
        body: SafeArea(
          top: false,
          left: !landscape,
          child: Column(
            children: [
              _StatusBar(channel: channel),
              Expanded(child: _MessageList(channel: channel)),
              const Divider(height: 1),
              const _Composer(),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _refresh(BuildContext context, String channel) async {
  final error = await context.read<MessagesCubit>().refresh(channel);
  if (error != null && context.mounted) showErrorSnackBar(context, error);
}

class _RefreshButton extends StatelessWidget {
  const _RefreshButton({required this.channel});

  final String channel;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final refreshing = context.select(
      (MessagesCubit c) => c.state.history(channel).refreshing,
    );
    return IconButton(
      tooltip: l.refresh,
      onPressed: refreshing ? null : () => _refresh(context, channel),
      icon: refreshing
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.refresh),
    );
  }
}

/// Отключение уведомлений канала. Счётчик непрочитанного продолжает работать.
class _MuteButton extends StatelessWidget {
  const _MuteButton({required this.channel});

  final String channel;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final muted = context.select(
      (MessagesCubit c) => c.state.metaOf(channel).muted,
    );
    return IconButton(
      tooltip: muted ? l.unmuteChannel : l.muteChannel,
      icon: Icon(muted ? Icons.notifications_off : Icons.notifications_none),
      onPressed: () async {
        await context.read<MessagesCubit>().setMuted(channel, !muted);
        if (context.mounted) {
          showInfoSnackBar(context, muted ? l.channelUnmuted : l.channelMuted);
        }
      },
    );
  }
}

/// Над списком: сохранённые данные и ошибка обновления или ход обновления.
class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.channel});

  final String channel;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final history = context.select(
      (MessagesCubit c) => c.state.history(channel),
    );
    if (!history.loaded) return const SizedBox.shrink();
    if (history.refreshError case final error?) {
      return StaleDataBanner(
        text: l.staleMessages,
        error: error,
        onRetry: () => _refresh(context, channel),
      );
    }
    if (history.fromCache && history.refreshing) {
      return Semantics(
        label: l.updating,
        child: const LinearProgressIndicator(minHeight: 2),
      );
    }
    return const SizedBox.shrink();
  }
}

class _MessageList extends StatefulWidget {
  const _MessageList({required this.channel});

  final String channel;

  @override
  State<_MessageList> createState() => _MessageListState();
}

/// Список строится вокруг точки привязки ([ChatCubit.anchorId]): сообщения
/// не новее неё растут вверх, новые — вниз. Подгрузка старых и приход новых
/// поэтому не сдвигают то, что пользователь сейчас читает. Если он был у конца
/// переписки, список докручивается вниз, иначе появляется «Новые сообщения».
class _MessageListState extends State<_MessageList> {
  late final ChatCubit _chat = context.read<ChatCubit>();
  late final MessagesCubit _messages = context.read<MessagesCubit>();
  late final ScrollController _scroll = ScrollController(
    initialScrollOffset: _chat.scrollOffset,
  )..addListener(_onScroll);

  static const _centerKey = ValueKey('center');

  /// Насколько близко к концу считается «дочитал».
  static const _bottomSlack = 48.0;

  String get _channel => widget.channel;

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    _chat.scrollOffset = position.pixels;
    final atBottom = position.pixels >= position.maxScrollExtent - _bottomSlack;
    if (atBottom != _chat.atBottom) setState(() => _chat.atBottom = atBottom);
    if (atBottom) _messages.markRead(_channel);
    final history = _messages.history(_channel);
    if (position.pixels <= position.minScrollExtent + 400 &&
        history.olderError == null) {
      _messages.loadOlder(_channel);
    }
  }

  /// После перестройки: если пользователь был внизу — остаёмся внизу.
  void _afterLayout(bool stick) {
    if (!mounted || !_scroll.hasClients) return;
    final position = _scroll.position;
    if (stick && position.pixels < position.maxScrollExtent) {
      _scroll.jumpTo(position.maxScrollExtent);
    }
    _onScroll();
  }

  void _jumpToEnd() {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(
      _scroll.position.maxScrollExtent,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final user = context.read<ChatRepository>().user;
    final history = context.select(
      (MessagesCubit c) => c.state.history(_channel),
    );
    final sentIds = context.select((MessagesCubit c) => c.state.sentIds);
    final unread = context.select(
      (MessagesCubit c) => c.state.unread(_channel, user),
    );
    final queue = context.select(
      (OutboxCubit c) => c.state.forChannel(_channel),
    );

    if (!history.loaded && queue.isEmpty) {
      if (history.refreshError case final error? when !history.refreshing) {
        return _NotLoaded(
          error: error,
          onRetry: () => _messages.refresh(_channel),
        );
      }
      return const Center(child: CircularProgressIndicator());
    }

    final messages = history.messages;
    if (history.loaded) _chat.anchorId ??= history.newestId ?? 0;
    final anchor = _chat.anchorId ?? 0;
    final split = messages.indexWhere((m) => m.id > anchor);
    final olderCount = split < 0 ? messages.length : split;
    final newerCount = messages.length - olderCount;

    Widget tile(int index) {
      final message = messages[index];
      return MessageTile(
        key: ValueKey('msg/${message.id}'),
        message: message,
        confirmed: sentIds.contains(message.id),
      );
    }

    final stick = _chat.atBottom;
    WidgetsBinding.instance.addPostFrameCallback((_) => _afterLayout(stick));

    return Stack(
      children: [
        CustomScrollView(
          controller: _scroll,
          center: _centerKey,
          // Точка привязки у нижнего края: короткая переписка прижата к низу.
          anchor: 1,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // До центра: растёт вверх, индекс 0 — ближайшее к центру сообщение.
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              sliver: SliverList.builder(
                itemCount: olderCount + 1,
                itemBuilder: (context, index) => index == olderCount
                    ? _HistoryHeader(channel: _channel, history: history)
                    : tile(olderCount - 1 - index),
              ),
            ),
            SliverPadding(
              key: _centerKey,
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              sliver: SliverList.builder(
                itemCount: newerCount + queue.length,
                itemBuilder: (context, index) {
                  if (index < newerCount) return tile(olderCount + index);
                  final item = queue[index - newerCount];
                  return QueuedTile(
                    key: ValueKey('out/${item.localId}'),
                    item: item,
                  );
                },
              ),
            ),
          ],
        ),
        if (!_chat.atBottom && unread > 0)
          PositionedDirectional(
            end: 12,
            bottom: 12,
            child: FloatingActionButton.extended(
              heroTag: null,
              onPressed: _jumpToEnd,
              icon: const Icon(Icons.arrow_downward),
              label: Text(l.newMessages),
            ),
          ),
      ],
    );
  }
}

/// Канал ни разу не загружался, а сервер недоступен.
class _NotLoaded extends StatelessWidget {
  const _NotLoaded({required this.error, required this.onRetry});

  final ApiException error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            Icon(Icons.cloud_off, size: 48, color: theme.colorScheme.error),
            Text(
              l.chatNotLoaded,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            Text(
              error is NetworkException
                  ? l.chatNotLoadedHint
                  : apiErrorText(l, error),
              textAlign: TextAlign.center,
            ),
            FilledButton.tonal(onPressed: onRetry, child: Text(l.retry)),
          ],
        ),
      ),
    );
  }
}

/// Верх истории: подгрузка, ошибка подгрузки, кнопка или «Начало переписки».
class _HistoryHeader extends StatelessWidget {
  const _HistoryHeader({required this.channel, required this.history});

  final String channel;
  final ChannelHistory history;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final messages = context.read<MessagesCubit>();
    final Widget child;
    if (history.loadingOlder || (!history.loaded && history.refreshing)) {
      child = const SizedBox.square(
        dimension: 24,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    } else if (!history.loaded) {
      child = Text(l.chatNotLoaded, style: theme.textTheme.bodyMedium);
    } else if (history.olderError != null) {
      child = Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Text(
            l.loadOlderFailed,
            style: TextStyle(color: theme.colorScheme.error),
          ),
          TextButton(
            onPressed: () => messages.loadOlder(channel),
            child: Text(l.retry),
          ),
        ],
      );
    } else if (history.messages.isEmpty) {
      child = Text(l.messagesEmpty, style: theme.textTheme.bodyMedium);
    } else if (history.hasMore) {
      child = TextButton.icon(
        onPressed: () => messages.loadOlder(channel),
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

  void _send() {
    // Своё сообщение должно быть видно: список прокрутится к концу.
    _cubit.atBottom = true;
    _cubit.send();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final canSend = context.select((ChatCubit c) => c.state.canSend);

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
              // Пустой текст не отправляется. Без сети сообщение встанет в очередь.
              onPressed: canSend ? _send : null,
              icon: const Icon(Icons.send),
            ),
          ],
        ),
      ),
    );
  }
}
