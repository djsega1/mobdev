import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../logic/home_cubit.dart';
import 'channels_pane.dart';
import 'chat_screen.dart';
import 'common.dart';
import 'image_viewer_screen.dart';

/// Навигация после входа. Стек страниц строится из [HomeState] и ориентации:
///
/// - портрет: список → чат → картинка;
/// - ландшафт: список + чат рядом → картинка.
///
/// Поворот лишь перестраивает стек из того же состояния, поэтому открытый чат и
/// картинка сохраняются, а запросов не происходит.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  bool _landscape = false;

  static const _homeKey = ValueKey('home');
  static const _imageKey = ValueKey('image');
  static ValueKey<String> _chatKey(String channel) => ValueKey('chat/$channel');

  List<Page<void>> _pages(HomeState state, bool landscape) => [
    MaterialPage(
      key: _homeKey,
      child: landscape ? const _SplitView() : const _ChannelsScreen(),
    ),
    if (!landscape && state.selected != null)
      MaterialPage(
        key: _chatKey(state.selected!),
        child: ChatScreen(
          key: ValueKey(state.selected),
          channel: state.selected!,
          landscape: false,
        ),
      ),
    if (state.image != null)
      MaterialPage(
        key: _imageKey,
        fullscreenDialog: true,
        child: ImageViewerScreen(path: state.image!.path),
      ),
  ];

  /// Страницу убрал пользователь («Назад», жест, кнопка в AppBar) — обновляем состояние.
  /// Страницы, которые пропали из-за поворота, по текущему состоянию уже не нужны,
  /// их игнорируем.
  void _onDidRemovePage(Page<Object?> page) {
    final home = context.read<HomeCubit>();
    final expected = _pages(home.state, _landscape).map((p) => p.key);
    if (!expected.contains(page.key)) return;
    if (page.key == _imageKey) {
      home.closeImage();
    } else if (page.key != _homeKey) {
      home.closeChat();
    }
  }

  @override
  Widget build(BuildContext context) {
    _landscape = MediaQuery.orientationOf(context) == Orientation.landscape;
    final state = context.watch<HomeCubit>().state;
    final pages = _pages(state, _landscape);
    // На корневом экране «Назад» обрабатывает система (сворачивает приложение).
    final handleBack =
        pages.length > 1 || (_landscape && state.selected != null);

    return NavigatorPopHandler<Object?>(
      enabled: handleBack,
      onPopWithResult: (_) => _navigatorKey.currentState?.maybePop(),
      child: Navigator(
        key: _navigatorKey,
        pages: pages,
        onDidRemovePage: _onDidRemovePage,
      ),
    );
  }
}

class _ChannelsScreen extends StatelessWidget {
  const _ChannelsScreen();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.channelsTitle),
        actions: const [NotificationsButton(), LogoutButton()],
      ),
      body: const SafeArea(top: false, child: ChannelsPane()),
    );
  }
}

/// Ландшафт: слева список, справа открытый чат или «Выберите чат».
class _SplitView extends StatelessWidget {
  const _SplitView();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final selected = context.select((HomeCubit c) => c.state.selected);
    final width = MediaQuery.sizeOf(context).width;

    // «Назад» с открытым чатом закрывает чат, список остаётся.
    return PopScope<Object?>(
      canPop: selected == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.read<HomeCubit>().closeChat();
      },
      child: Row(
        children: [
          SizedBox(
            width: (width * 0.36).clamp(240.0, 380.0),
            child: Scaffold(
              appBar: AppBar(
                title: Text(l.channelsTitle),
                actions: const [NotificationsButton(), LogoutButton()],
              ),
              body: const SafeArea(
                top: false,
                right: false,
                child: ChannelsPane(),
              ),
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: selected == null
                ? Scaffold(
                    body: Center(
                      child: Text(
                        l.selectChat,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  )
                : ChatScreen(
                    key: ValueKey(selected),
                    channel: selected,
                    landscape: true,
                  ),
          ),
        ],
      ),
    );
  }
}
