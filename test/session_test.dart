import 'dart:async';

import 'package:chat_app/data/draft_store.dart';
import 'package:chat_app/data/models.dart';
import 'package:chat_app/data/session_storage.dart';
import 'package:chat_app/logic/login_cubit.dart';
import 'package:chat_app/logic/session_cubit.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_server.dart';

void main() {
  late FakeServer server;
  late DraftStore drafts;
  late SessionCubit session;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    drafts = DraftStore(await SharedPreferences.getInstance());
    server = FakeServer();
    session = SessionCubit(
      api: server.api(),
      storage: const SessionStorage(),
      drafts: drafts,
    );
  });

  test(
    'без сохранённой сессии — экран входа, с сохранённой — сразу в чат',
    () async {
      await session.restore();
      expect(session.state, isA<SessionLoggedOut>());

      await const SessionStorage().write(
        const Session(user: 'alice', token: 't'),
      );
      final restored = SessionCubit(
        api: server.api(),
        storage: const SessionStorage(),
        drafts: drafts,
      );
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

  test(
    'выход удаляет данные входа и черновики только этого пользователя',
    () async {
      await drafts.saveDraft('alice', 'a@channel', 'secret plan');
      await drafts.saveDraft('bob', 'a@channel', 'bob text');
      await session.loggedIn(const Session(user: 'alice', token: 't'));

      await session.logout();
      expect(session.state, isA<SessionLoggedOut>());
      expect(await const SessionStorage().read(), isNull);
      expect(drafts.draft('alice', 'a@channel'), '');
      expect(drafts.draft('bob', 'a@channel'), 'bob text');
    },
  );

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
      server.failNext['login'] = offline;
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
