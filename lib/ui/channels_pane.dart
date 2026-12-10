import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../logic/channels_cubit.dart';
import '../logic/home_cubit.dart';
import 'common.dart';

/// Список каналов с состояниями загрузки, пустого списка и ошибки.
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

    switch (state.status) {
      case ChannelsStatus.loading:
        return const Center(child: CircularProgressIndicator());
      case ChannelsStatus.error:
        return ErrorView(
          error: state.error!,
          onRetry: context.read<ChannelsCubit>().load,
        );
      case ChannelsStatus.ready:
        break;
    }

    return RefreshIndicator(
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
                final title = channelTitle(channel);
                return ListTile(
                  key: ValueKey(channel),
                  selected: channel == selected,
                  selectedTileColor: Theme.of(context)
                      .colorScheme
                      .secondaryContainer,
                  leading: CircleAvatar(
                    child: Text(
                      title.isEmpty
                          ? '#'
                          : title.characters.first.toUpperCase(),
                    ),
                  ),
                  title: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => context.read<HomeCubit>().select(channel),
                );
              },
            ),
    );
  }
}
