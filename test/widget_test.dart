import 'package:chat_app/app.dart';
import 'package:chat_app/data/account_store.dart';
import 'package:chat_app/data/draft_store.dart';
import 'package:chat_app/data/models.dart';
import 'package:chat_app/data/session_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_server.dart';
import 'fakes.dart';

const portrait = Size(1080, 2340);
const landscape = Size(2340, 1080);

void main() {
  late FakeServer server;
  late DraftStore drafts;
  late MemoryFileStore files;
  late FakeNotifier notifier;
  late FakeNetwork network;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    drafts = DraftStore(await SharedPreferences.getInstance());
    files = MemoryFileStore();
    notifier = FakeNotifier();
    network = FakeNetwork();
    server = FakeServer()
      ..addChannel('news@channel', messages: 30)
      ..addChannel('cats@channel', messages: 3);
  });

  void setSize(WidgetTester tester, Size size) {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
  }

  Future<void> start(
    WidgetTester tester, {
    bool loggedIn = false,
    NotificationTarget? launchTarget,
  }) async {
    if (loggedIn) {
      server.tokens['saved'] = 'alice';
      await const SessionStorage().write(
        const Session(user: 'alice', token: 'saved'),
      );
    }
    await tester.pumpWidget(
      ChatApp(
        api: server.api(),
        sessionStorage: const SessionStorage(),
        drafts: drafts,
        accounts: AccountStorage(files),
        notifier: notifier,
        network: network,
        launchTarget: launchTarget,
        syncInterval: null,
      ),
    );
    await tester.pumpAndSettle();
  }

  /// «Перезапуск»: новое дерево виджетов, те же хранилища.
  Future<void> restart(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await start(tester);
  }

  testWidgets('вход: неверный пароль, затем верный', (tester) async {
    setSize(tester, portrait);
    await start(tester);

    await tester.enterText(find.widgetWithText(TextField, 'Login'), 'alice');
    await tester.enterText(find.widgetWithText(TextField, 'Password'), 'bad');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Invalid login or password'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Password'), 'pw');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('news'), findsOneWidget);
    expect(find.text('cats'), findsOneWidget);
  });

  testWidgets('ошибка сети при входе', (tester) async {
    setSize(tester, portrait);
    await start(tester);
    server.failNext['login'] = noNetwork;
    await tester.enterText(find.widgetWithText(TextField, 'Login'), 'alice');
    await tester.enterText(find.widgetWithText(TextField, 'Password'), 'pw');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Could not reach the server'), findsOneWidget);
  });

  testWidgets('сохранённая сессия пропускает экран входа', (tester) async {
    setSize(tester, portrait);
    await start(tester, loggedIn: true);
    expect(find.text('Channels'), findsOneWidget);
    expect(server.calls['login'], isNull);
  });

  testWidgets('портрет: список → чат → назад; поворот не делает запросов', (
    tester,
  ) async {
    setSize(tester, portrait);
    await start(tester, loggedIn: true);

    await tester.tap(find.text('news'));
    await tester.pumpAndSettle();
    expect(find.text('m30'), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'draft in news');
    await tester.pump();
    final calls = server.totalCalls;

    // Поворот в ландшафт: список слева, тот же чат справа, черновик на месте.
    setSize(tester, landscape);
    await tester.pumpAndSettle();
    expect(find.text('Channels'), findsOneWidget);
    expect(find.text('m30'), findsOneWidget);
    expect(find.text('draft in news'), findsOneWidget);
    final selected = tester.widget<ListTile>(
      find.widgetWithText(ListTile, 'news'),
    );
    expect(selected.selected, isTrue);

    // И обратно.
    setSize(tester, portrait);
    await tester.pumpAndSettle();
    expect(find.text('draft in news'), findsOneWidget);
    expect(server.totalCalls, calls, reason: 'поворот не вызывает запросов');

    // «Назад» из чата на портрете — к списку, без выхода из аккаунта.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('news'), findsOneWidget);
    expect(find.text('m30'), findsNothing);
  });

  testWidgets('ландшафт: «Выберите чат», выбор и закрытие чата', (
    tester,
  ) async {
    setSize(tester, landscape);
    await start(tester, loggedIn: true);
    expect(find.text('Select a chat'), findsOneWidget);

    await tester.tap(find.text('cats'));
    await tester.pumpAndSettle();
    expect(find.text('Select a chat'), findsNothing);

    // Системное «Назад» закрывает чат, список остаётся.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Select a chat'), findsOneWidget);
    expect(find.text('cats'), findsOneWidget);
  });

  testWidgets('черновики разных чатов переживают перезапуск', (tester) async {
    setSize(tester, landscape);
    await start(tester, loggedIn: true);
    await tester.tap(find.text('news'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'for news');
    await tester.tap(find.text('cats'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'for cats');
    await tester.pump();

    await restart(tester);
    await tester.tap(find.text('news'));
    await tester.pumpAndSettle();
    expect(find.text('for news'), findsOneWidget);
    await tester.tap(find.text('cats'));
    await tester.pumpAndSettle();
    expect(find.text('for cats'), findsOneWidget);
  });

  testWidgets('потерянный ответ: статус, предупреждение перед повтором', (
    tester,
  ) async {
    setSize(tester, portrait);
    await start(tester, loggedIn: true);
    await tester.tap(find.text('cats'));
    await tester.pumpAndSettle();

    server.failNext['messages'] = lostResponse;
    await tester.enterText(find.byType(TextField), 'hello cats');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(find.text('hello cats'), findsOneWidget);
    expect(find.text('Could not confirm sending'), findsOneWidget);

    await tester.tap(find.text('Send again'));
    await tester.pumpAndSettle();
    expect(find.text('Send again?'), findsOneWidget);
    await tester.tap(find.text('Send anyway'));
    await tester.pumpAndSettle();

    expect(find.text('Could not confirm sending'), findsNothing);
    expect(find.text('hello cats'), findsOneWidget);
    expect(find.text('Sent'), findsOneWidget);
  });

  testWidgets('без сети: «В очереди», изменить, уходит после появления сети', (
    tester,
  ) async {
    setSize(tester, portrait);
    await start(tester, loggedIn: true);
    await tester.tap(find.text('cats'));
    await tester.pumpAndSettle();

    network.online = false;
    await tester.enterText(find.byType(TextField), 'later');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Queued'), findsOneWidget);
    expect(server.calls['messages'], isNull);

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'later, edited');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('later, edited'), findsOneWidget);

    network.online = true;
    await tester.pumpAndSettle();
    expect(find.text('Queued'), findsNothing);
    expect(server.texts('cats@channel').last, 'later, edited');
    expect(find.text('later, edited'), findsOneWidget);
  });

  testWidgets(
    'без сети после перезапуска: сохранённые каналы и чат, «ещё не загружен» для нового',
    (tester) async {
      setSize(tester, portrait);
      await start(tester, loggedIn: true);
      await tester.tap(find.text('news'));
      await tester.pumpAndSettle();
      expect(find.text('m30'), findsOneWidget);

      server.offline = true;
      await restart(tester);
      expect(find.text('Showing the saved channel list'), findsOneWidget);
      // Список уже на экране, чат открыт заново.
      await tester.tap(find.text('news'));
      await tester.pumpAndSettle();
      expect(find.text('m30'), findsOneWidget);
      expect(find.text('Showing saved messages'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('cats'));
      await tester.pumpAndSettle();
      expect(find.text('This chat has not been loaded yet'), findsOneWidget);

      server.offline = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('m33'), findsOneWidget);
    },
  );

  testWidgets(
    'нажатие на уведомление в работающем приложении открывает канал',
    (tester) async {
      setSize(tester, portrait);
      await start(tester, loggedIn: true);
      notifier.tap(
        const NotificationTarget(user: 'alice', channel: 'cats@channel'),
      );
      await tester.pumpAndSettle();
      expect(find.text('m33'), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);
    },
  );

  testWidgets(
    'запуск из уведомления без сессии: сначала вход в тот же аккаунт, потом канал',
    (tester) async {
      setSize(tester, portrait);
      await start(
        tester,
        launchTarget: const NotificationTarget(
          user: 'alice',
          channel: 'cats@channel',
        ),
      );
      expect(
        find.text('Sign in as alice to open channel cats'),
        findsOneWidget,
      );

      await tester.enterText(find.widgetWithText(TextField, 'Password'), 'pw');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      expect(find.text('m33'), findsOneWidget);
    },
  );

  testWidgets('уведомление другого аккаунта не открывает канал', (
    tester,
  ) async {
    setSize(tester, portrait);
    await start(tester, loggedIn: true);
    notifier.tap(
      const NotificationTarget(user: 'bob', channel: 'cats@channel'),
    );
    await tester.pumpAndSettle();
    expect(find.text('m33'), findsNothing);
    expect(find.text('Channels'), findsOneWidget);
  });

  testWidgets(
    'новые сообщения не сдвигают прочитываемое: кнопка «Новые сообщения», счётчик',
    (tester) async {
      setSize(tester, portrait);
      await start(tester, loggedIn: true);
      await tester.tap(find.text('news'));
      await tester.pumpAndSettle();

      // Листаем вверх, к старым сообщениям.
      await tester.drag(find.text('m30'), const Offset(0, 500));
      await tester.pumpAndSettle();
      final reading = find.text('m20');
      expect(reading, findsOneWidget);
      expect(find.text('m30'), findsNothing);
      final before = tester.getTopLeft(reading);

      server.post('news@channel', 'bob', 'fresh');
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(reading), before, reason: 'позиция не сбита');
      expect(find.text('New messages'), findsOneWidget);

      // Канал не прочитан: в списке счётчик.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('1'), findsOneWidget);

      await tester.tap(find.text('news'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('New messages'));
      await tester.pumpAndSettle();
      expect(find.text('fresh'), findsOneWidget);
      expect(find.text('New messages'), findsNothing);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(
        find.text('1'),
        findsNothing,
        reason: 'дошёл до конца — прочитано',
      );
    },
  );

  testWidgets('отказ в разрешении на уведомления: пояснение, чат работает', (
    tester,
  ) async {
    setSize(tester, portrait);
    notifier.grant = false;
    await start(tester, loggedIn: true);
    await tester.tap(find.byTooltip('Turn on notifications'));
    await tester.pumpAndSettle();
    expect(notifier.permissionRequests, 1);
    expect(
      find.text(
        'Notification permission was not granted. Unread counters keep working.',
      ),
      findsOneWidget,
    );
    expect(find.byTooltip('Turn on notifications'), findsOneWidget);
  });

  testWidgets('401 открывает экран входа один раз', (tester) async {
    setSize(tester, portrait);
    await start(tester, loggedIn: true);
    await tester.tap(find.text('cats'));
    await tester.pumpAndSettle();

    server.rejectAllTokens = true;
    await tester.enterText(find.byType(TextField), 'x');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(find.text('Session expired. Please sign in again'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
    expect(await const SessionStorage().read(), isNull);
  });

  testWidgets(
    'выход: экран входа и удалённые черновики; у другого пользователя их нет',
    (tester) async {
      setSize(tester, portrait);
      server.users['bob'] = 'pw2';
      await start(tester, loggedIn: true);
      await tester.tap(find.text('cats'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'alice secret');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Sign out'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Sign out'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
      expect(drafts.draft('alice', 'cats@channel'), '');
      expect(
        await AccountStorage(files).open('alice').loadChannels(),
        isNull,
        reason: 'кэш аккаунта удалён',
      );

      await tester.enterText(find.widgetWithText(TextField, 'Login'), 'bob');
      await tester.enterText(find.widgetWithText(TextField, 'Password'), 'pw2');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('cats'));
      await tester.pumpAndSettle();
      expect(find.text('alice secret'), findsNothing);
    },
  );
}
