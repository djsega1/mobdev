import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api_exceptions.dart';
import '../l10n/app_localizations.dart';
import '../logic/session_cubit.dart';

String apiErrorText(AppLocalizations l, ApiException error) => switch (error) {
  NetworkException() => l.errorNetwork,
  UnauthorizedException() => l.sessionExpired,
  ServerException() || SessionClosedException() => l.errorServer,
};

/// `news@channel` → `news`.
String channelTitle(String channel) {
  const suffix = '@channel';
  if (channel.endsWith(suffix) && channel.length > suffix.length) {
    return channel.substring(0, channel.length - suffix.length);
  }
  return channel;
}

void showErrorSnackBar(BuildContext context, ApiException error) {
  // 401 уже обработан: сессия завершена и открыт экран входа с пояснением.
  if (error is UnauthorizedException || error is SessionClosedException) return;
  final l = AppLocalizations.of(context);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(apiErrorText(l, error))));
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
