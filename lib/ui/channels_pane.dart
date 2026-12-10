import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../data/chat_repository.dart';
import '../l10n/app_localizations.dart';
import '../logic/channels_cubit.dart';
import '../logic/home_cubit.dart';
import '../logic/messages_cubit.dart';
import 'common.dart';

/// Список каналов: из кэша сразу, со счётчиками непрочитанного.
class ChannelsPane extends StatelessWidget {
  const ChannelsPane({super.key});

  Future<void> _refresh(BuildContext context) async {
    final error = await context.read<ChannelsCubit>().refresh();
    if (error != null && context.mounted) showErrorSnackBar(context, error);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = context.watch<ChannelsCubit>().state;
    final selected = context.select((HomeCubit c) => c.state.selected);
    final messages = context.watch<MessagesCubit>().state;
    final user = context.read<ChatRepository>().user;

    switch (state.status) {
      case ChannelsStatus.loading:
        return const Center(child: CircularProgressIndicator());
      case ChannelsStatus.error:
        return ErrorView(
          error: state.error!,
          onRetry: context.read<ChannelsCubit>().refresh,
        );
      case ChannelsStatus.ready:
        break;
    }

    final list = RefreshIndicator(
      onRefresh: () => _refresh(context),
      child: state.channels.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(l.channelsEmpty, textAlign: TextAlign.center),
                ),
              ],
            )
          : ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: state.channels.length,
              itemBuilder: (context, index) {
                final channel = state.channels[index];
                return _ChannelTile(
                  key: ValueKey(channel),
                  channel: channel,
                  selected: channel == selected,
                  unread: messages.unread(channel, user),
                  muted: messages.metaOf(channel).muted,
                );
              },
            ),
    );

    return Column(
      children: [
        if (state.error case final error?)
          StaleDataBanner(
            text: l.staleChannels,
            error: error,
            onRetry: () => _refresh(context),
          )
        else if (state.fromCache && state.refreshing)
          const LinearProgressIndicator(minHeight: 2),
        Expanded(child: list),
      ],
    );
  }
}

class _ChannelTile extends StatelessWidget {
  const _ChannelTile({
    super.key,
    required this.channel,
    required this.selected,
    required this.unread,
    required this.muted,
  });

  final String channel;
  final bool selected;
  final int unread;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final title = channelTitle(channel);
    return ListTile(
      selected: selected,
      selectedTileColor: theme.colorScheme.secondaryContainer,
      leading: CircleAvatar(
        child: Text(title.isEmpty ? '#' : title.characters.first.toUpperCase()),
      ),
      title: Text(
        title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: unread > 0 ? const TextStyle(fontWeight: FontWeight.bold) : null,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          if (muted)
            Icon(
              Icons.notifications_off_outlined,
              size: 18,
              semanticLabel: l.channelMuted,
              color: theme.colorScheme.outline,
            ),
          if (unread > 0)
            Semantics(
              label: l.unreadCount(unread),
              child: ExcludeSemantics(
                child: Badge.count(
                  count: unread,
                  backgroundColor: muted
                      ? theme.colorScheme.outline
                      : theme.colorScheme.primary,
                  textColor: muted
                      ? theme.colorScheme.surface
                      : theme.colorScheme.onPrimary,
                ),
              ),
            ),
        ],
      ),
      onTap: () => context.read<HomeCubit>().select(channel),
    );
  }
}
