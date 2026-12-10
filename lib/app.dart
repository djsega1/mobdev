import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'data/chat_api.dart';
import 'data/chat_repository.dart';
import 'data/draft_store.dart';
import 'data/models.dart';
import 'data/session_storage.dart';
import 'l10n/app_localizations.dart';
import 'logic/channels_cubit.dart';
import 'logic/home_cubit.dart';
import 'logic/session_cubit.dart';
import 'ui/home_shell.dart';
import 'ui/login_screen.dart';

/// Корень приложения: зависимости, локализация и переключение «вход ↔ сессия».
class ChatApp extends StatefulWidget {
  const ChatApp({
    super.key,
    required this.api,
    required this.sessionStorage,
    required this.drafts,
  });

  final ChatApi api;
  final SessionStorage sessionStorage;
  final DraftStore drafts;

  @override
  State<ChatApp> createState() => _ChatAppState();
}

class _ChatAppState extends State<ChatApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  late final SessionCubit _session = SessionCubit(
    api: widget.api,
    storage: widget.sessionStorage,
    drafts: widget.drafts,
  )..restore();

  @override
  void dispose() {
    _session.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: widget.api),
        RepositoryProvider.value(value: widget.drafts),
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
              SessionLoggedOut(:final expired) => LoginScreen(expired: expired),
              SessionActive(:final session) => SessionScope(
                key: ValueKey(session),
                session: session,
              ),
            },
          ),
        ),
      ),
    );
  }
}

/// Всё, что живёт ровно одну сессию. При выходе или 401 удаляется целиком:
/// репозиторий закрывается, и ответы незавершённых запросов никуда не попадут.
class SessionScope extends StatefulWidget {
  const SessionScope({super.key, required this.session});

  final Session session;

  @override
  State<SessionScope> createState() => _SessionScopeState();
}

class _SessionScopeState extends State<SessionScope> {
  late final ChatRepository _repository = ChatRepository(
    api: context.read<ChatApi>(),
    session: widget.session,
    onUnauthorized: context.read<SessionCubit>().unauthorized,
  );
  late final HomeCubit _home = HomeCubit(
    repository: _repository,
    drafts: context.read<DraftStore>(),
  );
  // Загрузка запускается при создании, а не в build: перерисовка её не повторит.
  late final ChannelsCubit _channels = ChannelsCubit(_repository)..load();

  @override
  void dispose() {
    _repository.close();
    _home.close();
    _channels.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider.value(
      value: _repository,
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: _home),
          BlocProvider.value(value: _channels),
        ],
        child: const HomeShell(),
      ),
    );
  }
}
