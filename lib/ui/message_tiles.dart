import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/chat_repository.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../logic/chat_cubit.dart';
import '../logic/home_cubit.dart';

/// Сообщение с сервера: текст или превью картинки из `/thumb/`.
class MessageTile extends StatelessWidget {
  const MessageTile({
    super.key,
    required this.message,
    required this.confirmed,
  });

  final Message message;

  /// Отправлено с этого устройства и подтверждено сервером.
  final bool confirmed;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final repository = context.read<ChatRepository>();
    final own = message.from == repository.user;
    final locale = Localizations.localeOf(context).toString();

    final content = switch (message.content) {
      TextContent(:final text) => Text(text),
      ImageContent(:final path) => _Thumbnail(
        url: repository.thumbUrl(path),
        label: l.imageFrom(message.from),
        onTap: () => context.read<HomeCubit>().openImage(path),
      ),
    };

    return _Bubble(
      own: own,
      children: [
        if (!own)
          Text(
            message.from,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        content,
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (message.time != null)
              Text(
                _formatTime(message.time!, locale),
                style: theme.textTheme.labelSmall,
              ),
            if (confirmed) ...[
              const SizedBox(width: 6),
              _Status(icon: Icons.done, text: l.statusSent),
            ],
          ],
        ),
      ],
    );
  }

  static String _formatTime(DateTime time, String locale) {
    final now = DateTime.now();
    final today =
        time.year == now.year && time.month == now.month && time.day == now.day;
    return today
        ? DateFormat.Hm(locale).format(time)
        : DateFormat.yMd(locale).add_Hm().format(time);
  }
}

/// Своё исходящее сообщение, ещё не связанное с серверным.
class OutgoingTile extends StatelessWidget {
  const OutgoingTile({super.key, required this.item});

  final OutgoingMessage item;

  Future<void> _retry(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final cubit = context.read<ChatCubit>();
    // Сервер мог принять сообщение, а ответ потеряться: предупреждаем перед повтором.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.retryDialogTitle),
        content: Text(l.retryDialogBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.retryDialogConfirm),
          ),
        ],
      ),
    );
    if (confirmed == true) await cubit.retry(item.localId);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final status = switch (item.status) {
      OutgoingStatus.sending => _Status(progress: true, text: l.statusSending),
      OutgoingStatus.sent => _Status(icon: Icons.done, text: l.statusSent),
      OutgoingStatus.uncertain => _Status(
        icon: Icons.error_outline,
        text: l.statusUncertain,
        color: theme.colorScheme.error,
      ),
    };

    return _Bubble(
      own: true,
      children: [
        Text(item.text),
        status,
        if (item.status == OutgoingStatus.uncertain)
          Wrap(
            spacing: 4,
            children: [
              TextButton.icon(
                onPressed: context.select((ChatCubit c) => c.state.isSending)
                    ? null
                    : () => _retry(context),
                icon: const Icon(Icons.refresh),
                label: Text(l.retrySend),
              ),
              TextButton.icon(
                onPressed: () =>
                    context.read<ChatCubit>().returnToEditor(item.localId),
                icon: const Icon(Icons.edit),
                label: Text(l.returnToEditor),
              ),
            ],
          ),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.own, required this.children});

  final bool own;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: own
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.8,
        ),
        child: Card(
          color: own ? scheme.primaryContainer : scheme.surfaceContainerHigh,
          margin: const EdgeInsets.symmetric(vertical: 3),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            child: Column(
              crossAxisAlignment: own
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              spacing: 4,
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({
    required this.text,
    this.icon,
    this.progress = false,
    this.color,
  });

  final String text;
  final IconData? icon;
  final bool progress;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: color);
    return Semantics(
      liveRegion: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (progress)
            const SizedBox.square(
              dimension: 12,
              child: CircularProgressIndicator(strokeWidth: 1.5),
            )
          else if (icon != null)
            Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Flexible(child: Text(text, style: style)),
        ],
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({
    required this.url,
    required this.label,
    required this.onTap,
  });

  final Uri url;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: label,
      hint: l.openImageHint,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: 120,
              minHeight: 120,
              maxHeight: 220,
            ),
            child: Image.network(
              url.toString(),
              fit: BoxFit.cover,
              loadingBuilder: (context, child, progress) => progress == null
                  ? child
                  : const SizedBox.square(
                      dimension: 120,
                      child: Center(child: CircularProgressIndicator()),
                    ),
              errorBuilder: (context, error, stack) => const SizedBox.square(
                dimension: 120,
                child: Icon(Icons.broken_image_outlined, size: 40),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
