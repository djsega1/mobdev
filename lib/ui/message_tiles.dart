import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/chat_repository.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../logic/chat_cubit.dart';
import '../logic/home_cubit.dart';
import '../logic/outbox_cubit.dart';
import 'cached_image.dart';
import 'common.dart';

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
    final own = message.from == context.read<ChatRepository>().user;
    final locale = Localizations.localeOf(context).toString();

    final content = switch (message.content) {
      TextContent(:final text) => Text(text),
      ImageContent(:final path) => _Thumbnail(
        path: path,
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

/// Сообщение из очереди исходящих: статус и доступные действия.
class QueuedTile extends StatelessWidget {
  const QueuedTile({super.key, required this.item});

  final QueuedMessage item;

  /// Повтор неподтверждённого: сервер мог принять сообщение, поэтому сначала
  /// предупреждаем о дубле. Отклонённое сервером повторяется без вопроса.
  Future<void> _retry(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final outbox = context.read<OutboxCubit>();
    if (item.status == QueueStatus.uncertain) {
      final confirmed = await _confirm(
        context,
        title: l.retryDialogTitle,
        body: l.retryDialogBody,
        action: l.retryDialogConfirm,
      );
      if (!confirmed) return;
    }
    await outbox.retry(item.localId);
  }

  Future<void> _remove(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final outbox = context.read<OutboxCubit>();
    if (item.status != QueueStatus.queued) {
      final confirmed = await _confirm(
        context,
        title: l.removeTitle,
        body: l.removeBody,
        action: l.removeFromQueue,
      );
      if (!confirmed) return;
    }
    await outbox.remove(item.localId);
  }

  Future<void> _edit(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final outbox = context.read<OutboxCubit>();
    final text = await showDialog<String>(
      context: context,
      builder: (context) => _EditDialog(initial: item.text),
    );
    if (text == null || text == item.text) return;
    final ok = await outbox.edit(item.localId, text);
    if (!ok && context.mounted) showInfoSnackBar(context, l.editTooLate);
  }

  static Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String body,
    required String action,
  }) async {
    final l = AppLocalizations.of(context);
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final error = theme.colorScheme.error;
    final status = switch (item.status) {
      QueueStatus.queued => _Status(icon: Icons.schedule, text: l.statusQueued),
      QueueStatus.sending => _Status(progress: true, text: l.statusSending),
      QueueStatus.uncertain => _Status(
        icon: Icons.error_outline,
        text: l.statusUncertain,
        color: error,
      ),
      QueueStatus.failed => _Status(
        icon: Icons.block,
        text: l.statusFailed,
        color: error,
      ),
    };
    final blocked =
        item.status == QueueStatus.uncertain ||
        item.status == QueueStatus.failed;

    return _Bubble(
      own: true,
      faded: item.status == QueueStatus.queued,
      children: [
        Text(item.text),
        status,
        if (item.status == QueueStatus.uncertain)
          Text(l.uncertainHint, style: theme.textTheme.bodySmall),
        if (blocked) Text(l.queueWaits, style: theme.textTheme.bodySmall),
        if (item.status == QueueStatus.queued)
          Wrap(
            spacing: 4,
            children: [
              TextButton.icon(
                onPressed: () => _edit(context),
                icon: const Icon(Icons.edit),
                label: Text(l.editQueued),
              ),
              TextButton.icon(
                onPressed: () => _remove(context),
                icon: const Icon(Icons.close),
                label: Text(l.cancelQueued),
              ),
            ],
          ),
        if (blocked)
          Wrap(
            spacing: 4,
            children: [
              TextButton.icon(
                onPressed: () => _retry(context),
                icon: const Icon(Icons.refresh),
                label: Text(l.retrySend),
              ),
              TextButton.icon(
                onPressed: () => _remove(context),
                icon: const Icon(Icons.delete_outline),
                label: Text(l.removeFromQueue),
              ),
              TextButton.icon(
                onPressed: () => context.read<ChatCubit>().moveToEditor(
                  item.localId,
                  item.text,
                ),
                icon: const Icon(Icons.edit_note),
                label: Text(l.returnToEditor),
              ),
            ],
          ),
      ],
    );
  }
}

class _EditDialog extends StatefulWidget {
  const _EditDialog({required this.initial});

  final String initial;

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.editTitle),
      content: TextField(
        controller: _text,
        autofocus: true,
        minLines: 1,
        maxLines: 6,
        decoration: InputDecoration(
          labelText: l.messageHint,
          border: const OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
        ListenableBuilder(
          listenable: _text,
          builder: (context, _) => TextButton(
            onPressed: _text.text.trim().isEmpty
                ? null
                : () => Navigator.pop(context, _text.text),
            child: Text(l.save),
          ),
        ),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.own,
    required this.children,
    this.faded = false,
  });

  final bool own;
  final bool faded;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = own ? scheme.primaryContainer : scheme.surfaceContainerHigh;
    return Align(
      alignment: own
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.8,
        ),
        child: Card(
          color: faded ? color.withValues(alpha: 0.6) : color,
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

/// Превью из кэша. Без сети и без сохранённого превью — значок и пояснение.
class _Thumbnail extends StatelessWidget {
  const _Thumbnail({
    required this.path,
    required this.label,
    required this.onTap,
  });

  final String path;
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
            child: CachedImageView(
              kind: ImageKind.thumb,
              path: path,
              fit: BoxFit.cover,
              placeholder: const SizedBox.square(
                dimension: 120,
                child: Center(child: CircularProgressIndicator()),
              ),
              errorBuilder: (context, error, retry) => SizedBox(
                width: 140,
                height: 120,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      isOffline(error)
                          ? Icons.cloud_off
                          : Icons.broken_image_outlined,
                      size: 36,
                    ),
                    if (isOffline(error))
                      Padding(
                        padding: const EdgeInsets.all(4),
                        child: Text(
                          l.thumbUnavailable,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
