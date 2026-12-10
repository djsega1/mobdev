import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api_exceptions.dart';
import '../l10n/app_localizations.dart';
import '../logic/messages_cubit.dart';
import '../logic/session_cubit.dart';

export '../data/models.dart' show channelTitle;

String apiErrorText(AppLocalizations l, ApiException error) => switch (error) {
  NetworkException() => l.errorNetwork,
  UnauthorizedException() => l.sessionExpired,
  ServerException() || SessionClosedException() => l.errorServer,
};

void showErrorSnackBar(BuildContext context, ApiException error) {
  // 401 уже обработан: сессия завершена и открыт экран входа с пояснением.
  if (error is UnauthorizedException || error is SessionClosedException) return;
  final l = AppLocalizations.of(context);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(apiErrorText(l, error))));
}

void showInfoSnackBar(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// Обновление не удалось, на экране сохранённые данные: объясняем и даём повторить.
class StaleDataBanner extends StatelessWidget {
  const StaleDataBanner({
    super.key,
    required this.text,
    required this.error,
    required this.onRetry,
  });

  final String text;
  final ApiException error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    // 401 уже обработан: сессия завершена и открыт экран входа.
    if (error is UnauthorizedException || error is SessionClosedException) {
      return const SizedBox.shrink();
    }
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.secondaryContainer,
      child: Semantics(
        liveRegion: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              Icon(
                error is NetworkException ? Icons.wifi_off : Icons.cloud_off,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(text, style: theme.textTheme.labelLarge),
                    Text(
                      apiErrorText(l, error),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              TextButton(onPressed: onRetry, child: Text(l.retry)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Общий переключатель уведомлений аккаунта. Включение спрашивает разрешение.
class NotificationsButton extends StatelessWidget {
  const NotificationsButton({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (enabled, permitted) = context.select(
      (MessagesCubit c) =>
          (c.state.notificationsEnabled, c.state.notificationsPermitted),
    );
    final active = enabled && permitted;
    return IconButton(
      tooltip: !enabled
          ? l.notificationsEnable
          : permitted
          ? l.notificationsDisable
          : l.notificationsBlocked,
      icon: Icon(
        !enabled
            ? Icons.notifications_off_outlined
            : permitted
            ? Icons.notifications_active
            : Icons.notifications_paused_outlined,
      ),
      onPressed: () async {
        final cubit = context.read<MessagesCubit>();
        final ok = await cubit.setNotificationsEnabled(!active);
        if (!context.mounted) return;
        showInfoSnackBar(
          context,
          active
              ? l.notificationsOff
              : ok
              ? l.notificationsOn
              : l.notificationsDenied,
        );
      },
    );
  }
}

/// Ошибка на весь блок с кнопкой повтора.
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, required this.onRetry});

  final ApiException error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              error is NetworkException ? Icons.wifi_off : Icons.cloud_off,
              size: 48,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(apiErrorText(l, error), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.tonal(onPressed: onRetry, child: Text(l.retry)),
          ],
        ),
      ),
    );
  }
}

class LogoutButton extends StatelessWidget {
  const LogoutButton({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return IconButton(
      tooltip: l.logout,
      icon: const Icon(Icons.logout),
      onPressed: () async {
        final session = context.read<SessionCubit>();
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(l.logoutTitle),
            content: Text(l.logoutBody),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(l.cancel),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(l.logout),
              ),
            ],
          ),
        );
        if (confirmed == true) await session.logout();
      },
    );
  }
}
