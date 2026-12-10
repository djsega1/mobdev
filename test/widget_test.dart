import 'package:chat_app/app.dart';
import 'package:chat_app/data/draft_store.dart';
import 'package:chat_app/data/models.dart';
import 'package:chat_app/data/session_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_server.dart';

const portrait = Size(1080, 2340);
const landscape = Size(2340, 1080);

void main() {
  late FakeServer server;
  late DraftStore drafts;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    drafts = DraftStore(await SharedPreferences.getInstance());
    server = FakeServer()
      ..addChannel('news@channel', messages: 30)
      ..addChannel('cats@channel', messages: 3);
  });

  void setSize(WidgetTester tester, Size size) {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
  }

  Future<void> start(WidgetTester tester, {bool loggedIn = false}) async {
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
      ),
    );
    await tester.pumpAndSettle();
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
    server.failNext['login'] = offline;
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

    // «Перезапуск»: новое дерево виджетов, те же хранилища.
    await tester.pumpWidget(const SizedBox());
    await start(tester);
    await tester.tap(find.text('news'));
    await tester.pumpAndSettle();
    expect(find.text('for news'), findsOneWidget);
    await tester.tap(find.text('cats'));
    await tester.pumpAndSettle();
    expect(find.text('for cats'), findsOneWidget);
  });

  testWidgets('сбой отправки: статус, предупреждение перед повтором', (
    tester,
  ) async {
    setSize(tester, portrait);
    await start(tester, loggedIn: true);
    await tester.tap(find.text('cats'));
    await tester.pumpAndSettle();

    server.failNext['messages'] = offline;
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
