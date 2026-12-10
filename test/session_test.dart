import 'dart:async';

import 'package:chat_app/data/account_store.dart';
import 'package:chat_app/data/draft_store.dart';
import 'package:chat_app/data/models.dart';
import 'package:chat_app/data/session_storage.dart';
import 'package:chat_app/logic/login_cubit.dart';
import 'package:chat_app/logic/session_cubit.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_server.dart';
import 'fakes.dart';

void main() {
  late FakeServer server;
  late DraftStore drafts;
  late MemoryFileStore files;
  late FakeNotifier notifier;
  late SessionCubit session;

  SessionCubit sessionCubit() => SessionCubit(
    api: server.api(),
    storage: const SessionStorage(),
    drafts: drafts,
    accounts: AccountStorage(files),
    notifier: notifier,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    drafts = DraftStore(await SharedPreferences.getInstance());
    server = FakeServer();
    files = MemoryFileStore();
    notifier = FakeNotifier();
    session = sessionCubit();
  });

  test(
    'без сохранённой сессии — экран входа, с сохранённой — сразу в чат',
    () async {
      await session.restore();
      expect(session.state, isA<SessionLoggedOut>());

      await const SessionStorage().write(
        const Session(user: 'alice', token: 't'),
      );
      final restored = sessionCubit();
      await restored.restore();
      expect((restored.state as SessionActive).session.user, 'alice');
    },
  );

  test('несколько 401 подряд завершают сессию один раз', () async {
    const s = Session(user: 'alice', token: 't');
    await session.loggedIn(s);
    final states = <SessionState>[];
    final sub = session.stream.listen(states.add);

    await Future.wait([
      session.unauthorized(s),
      session.unauthorized(s),
      session.unauthorized(s),
    ]);
    await pumpEventQueue();
    await sub.cancel();

    expect(states, hasLength(1));
    expect((states.single as SessionLoggedOut).expired, isTrue);
    expect(await const SessionStorage().read(), isNull);
  });

  test('401 от старой сессии не трогает новую', () async {
    const old = Session(user: 'alice', token: 'old');
    const fresh = Session(user: 'alice', token: 'new');
    await session.loggedIn(fresh);
    await session.unauthorized(old);
    expect(session.state, isA<SessionActive>());
  });

  test('выход удаляет вход, кэш, очередь, черновики и уведомления только этого аккаунта', () async {
    final accounts = AccountStorage(files);
    await drafts.saveDraft('alice', 'a@channel', 'secret plan');
    await drafts.saveDraft('bob', 'a@channel', 'bob text');
    await accounts.open('alice').saveChannels(['a@channel']);
    await accounts.open('alice').saveQueue([
      const QueuedMessage(
        localId: '1',
        channel: 'a@channel',
        text: 'queued',
        status: QueueStatus.queued,
      ),
    ]);
    await accounts.open('bob').saveChannels(['b@channel']);
    notifier.active.addAll(const [
      NotificationTarget(user: 'alice', channel: 'a@channel'),
      NotificationTarget(user: 'bob', channel: 'b@channel'),
    ]);
    await session.loggedIn(const Session(user: 'alice', token: 't'));

    await session.logout();
    expect(session.state, isA<SessionLoggedOut>());
    expect(await const SessionStorage().read(), isNull);
    expect(drafts.draft('alice', 'a@channel'), '');
    expect(drafts.draft('bob', 'a@channel'), 'bob text');
    expect(await accounts.open('alice').loadChannels(), isNull);
    expect(await accounts.open('alice').loadQueue(), isEmpty);
    expect(await accounts.open('bob').loadChannels(), ['b@channel']);
    expect(notifier.active.map((t) => t.user), ['bob']);
  });

  test('401 не удаляет кэш и очередь: они вернутся после входа', () async {
    const s = Session(user: 'alice', token: 't');
    await AccountStorage(files).open('alice').saveChannels(['a@channel']);
    await session.loggedIn(s);
    await session.unauthorized(s);
    expect(await AccountStorage(files).open('alice').loadChannels(), [
      'a@channel',
    ]);
  });

  group('вход', () {
    LoginCubit login() =>
        LoginCubit(api: server.api(), onSuccess: session.loggedIn);

    test('неверный пароль, затем верный', () async {
      final c = login();
      await c.submit('alice', 'wrong');
      expect(c.state.error, LoginError.invalidCredentials);
      await c.submit(' alice ', 'pw');
      expect((session.state as SessionActive).session.user, 'alice');
    });

    test('ошибки сети и сервера различаются', () async {
      final c = login();
      server.failNext['login'] = noNetwork;
      await c.submit('alice', 'pw');
      expect(c.state.error, LoginError.network);
      server.failNext['login'] = 502;
      await c.submit('alice', 'pw');
      expect(c.state.error, LoginError.server);
    });

    test('повторное нажатие во время запроса не отправляет второй', () async {
      final c = login();
      server.gates['login'] = Completer();
      final first = c.submit('alice', 'pw');
      expect(c.state.submitting, isTrue);
      final second = c.submit('alice', 'pw');
      server.gates.remove('login')!.complete();
      await Future.wait([first, second]);
      expect(server.calls['login'], 1);
    });

    test('пустые поля не отправляются', () async {
      final c = login();
      await c.submit('  ', 'pw');
      expect(c.state.error, LoginError.emptyFields);
      expect(server.calls['login'], isNull);
    });
  });
}
