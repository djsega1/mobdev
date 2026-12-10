import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'data/account_store.dart';
import 'data/chat_api.dart';
import 'data/chat_repository.dart';
import 'data/draft_store.dart';
import 'data/image_store.dart';
import 'data/models.dart';
import 'data/session_storage.dart';
import 'l10n/app_localizations.dart';
import 'logic/channels_cubit.dart';
import 'logic/home_cubit.dart';
import 'logic/messages_cubit.dart';
import 'logic/outbox_cubit.dart';
import 'logic/session_cubit.dart';
import 'logic/sync_controller.dart';
import 'platform/network_status.dart';
import 'platform/notifier.dart';
import 'ui/home_shell.dart';
import 'ui/login_screen.dart';

/// Корень приложения: зависимости, локализация, переключение «вход ↔ сессия»
/// и переход из уведомления.
class ChatApp extends StatefulWidget {
  const ChatApp({
    super.key,
    required this.api,
    required this.sessionStorage,
    required this.drafts,
    required this.accounts,
    required this.notifier,
    required this.network,
    this.launchTarget,
    this.syncInterval = const Duration(seconds: 30),
  });

  final ChatApi api;
  final SessionStorage sessionStorage;
  final DraftStore drafts;
  final AccountStorage accounts;
  final Notifier notifier;
  final NetworkStatus network;

  /// Уведомление, нажатием на которое запустили приложение.
  final NotificationTarget? launchTarget;

  /// Интервал проверки сервера; null — без таймера (тесты).
  final Duration? syncInterval;

  @override
  State<ChatApp> createState() => _ChatAppState();
}

class _ChatAppState extends State<ChatApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  late final SessionCubit _session = SessionCubit(
    api: widget.api,
    storage: widget.sessionStorage,
    drafts: widget.drafts,
    accounts: widget.accounts,
    notifier: widget.notifier,
  )..restore();

  /// Канал из нажатого уведомления, который ещё не открыт. Ждёт входа,
  /// если сессия завершилась.
  late final _target = ValueNotifier<NotificationTarget?>(widget.launchTarget);
  late final StreamSubscription<NotificationTarget> _taps = widget.notifier.taps
      .listen((target) => _target.value = target);

  @override
  void initState() {
    super.initState();
    _taps;
  }

  @override
  void dispose() {
    unawaited(_taps.cancel());
    _target.dispose();
    _session.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: widget.api),
        RepositoryProvider.value(value: widget.drafts),
        RepositoryProvider.value(value: widget.accounts),
        RepositoryProvider.value(value: widget.notifier),
        RepositoryProvider.value(value: widget.network),
      ],
      child: BlocProvider.value(
        value: _session,
        child: MaterialApp(
          navigatorKey: _navigatorKey,
          onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
          theme: ThemeData(colorSchemeSeed: Colors.teal),
          darkTheme: ThemeData(
            colorSchemeSeed: Colors.teal,
            brightness: Brightness.dark,
          ),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: BlocConsumer<SessionCubit, SessionState>(
            listenWhen: (prev, curr) => curr is SessionLoggedOut,
            // Диалоги, открытые в сессии (выход, повтор отправки), закрываются вместе с ней.
            listener: (context, state) =>
                _navigatorKey.currentState?.popUntil((route) => route.isFirst),
            builder: (context, state) => switch (state) {
              SessionRestoring() => const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              ),
              SessionLoggedOut(:final expired) =>
                ValueListenableBuilder<NotificationTarget?>(
                  valueListenable: _target,
                  builder: (context, target, _) =>
                      LoginScreen(expired: expired, target: target),
                ),
              SessionActive(:final session) => SessionScope(
                key: ValueKey(session),
                session: session,
                target: _target,
                syncInterval: widget.syncInterval,
              ),
            },
          ),
        ),
      ),
    );
  }
}

/// Всё, что живёт ровно одну сессию. При выходе или 401 удаляется целиком:
/// репозиторий закрывается, ответы незавершённых запросов никуда не попадут,
/// а кэш аккаунта не показывается до повторного входа.
class SessionScope extends StatefulWidget {
  const SessionScope({
    super.key,
    required this.session,
    required this.target,
    this.syncInterval,
  });

  final Session session;
  final ValueNotifier<NotificationTarget?> target;
  final Duration? syncInterval;

  @override
  State<SessionScope> createState() => _SessionScopeState();
}

class _SessionScopeState extends State<SessionScope> {
  late final ChatRepository _repository = ChatRepository(
    api: context.read<ChatApi>(),
    session: widget.session,
    onUnauthorized: context.read<SessionCubit>().unauthorized,
  );
  late final AccountStore _store = context.read<AccountStorage>().open(
    widget.session.user,
  );
  late final ImageStore _images = ImageStore(
    store: _store,
    download: _repository.image,
  );
  late final MessagesCubit _messages = MessagesCubit(
    repository: _repository,
    store: _store,
    notifier: context.read<Notifier>(),
    openChannel: () => _home.state.selected,
  );
  late final OutboxCubit _outbox = OutboxCubit(
    repository: _repository,
    store: _store,
    messages: _messages,
    network: context.read<NetworkStatus>(),
  );
  late final HomeCubit _home = HomeCubit(
    user: widget.session.user,
    drafts: context.read<DraftStore>(),
    outbox: _outbox,
    messages: _messages,
  );
  // Загрузка запускается при создании, а не в build: перерисовка её не повторит.
  late final ChannelsCubit _channels = ChannelsCubit(_repository, _store)
    ..load();
  late final SyncController _sync = SyncController(
    channels: _channels,
    messages: _messages,
    outbox: _outbox,
    network: context.read<NetworkStatus>(),
    openChannel: () => _home.state.selected,
    interval: widget.syncInterval,
  );
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _sync.start();
    // Проверки — только пока приложение на экране; при возвращении — сразу.
    _lifecycle = AppLifecycleListener(
      onResume: _sync.resume,
      onHide: _sync.pause,
    );
    widget.target.addListener(_openTarget);
    _openTarget();
  }

  /// Уведомление этого аккаунта открывает свой канал. Уведомление другого
  /// аккаунта не открывается: канал показывается только после входа в тот же аккаунт.
  void _openTarget() {
    final target = widget.target.value;
    if (target == null) return;
    if (target.user == widget.session.user) _home.select(target.channel);
    // Сброс после текущей сборки: слушатели не должны перестраиваться посреди неё.
    scheduleMicrotask(() {
      if (widget.target.value == target) widget.target.value = null;
    });
  }

  @override
  void dispose() {
    widget.target.removeListener(_openTarget);
    _lifecycle.dispose();
    _sync.dispose();
    _repository.close();
    _home.close();
    _channels.close();
    _outbox.close();
    _messages.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: _repository),
        RepositoryProvider.value(value: _images),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: _messages),
          BlocProvider.value(value: _outbox),
          BlocProvider.value(value: _home),
          BlocProvider.value(value: _channels),
        ],
        child: const HomeShell(),
      ),
    );
  }
}
