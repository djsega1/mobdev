import 'dart:async';

import 'package:chat_app/data/api_exceptions.dart';
import 'package:chat_app/data/chat_repository.dart';
import 'package:chat_app/data/draft_store.dart';
import 'package:chat_app/data/models.dart';
import 'package:chat_app/logic/chat_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_server.dart';

void main() {
  late FakeServer server;
  late DraftStore drafts;
  late ChatRepository repository;
  var unauthorizedCalls = 0;
  const channel = 'news@channel';

  ChatRepository repoFor(String user) {
    final token = 'token-$user';
    server.tokens[token] = user;
    return ChatRepository(
      api: server.api(),
      session: Session(user: user, token: token),
      onUnauthorized: (_) => unauthorizedCalls++,
    );
  }

  ChatCubit cubit({ChatRepository? repo}) => ChatCubit(
    channel: channel,
    repository: repo ?? repository,
    drafts: drafts,
  );

  List<int> ids(ChatCubit c) => [for (final m in c.state.messages) m.id];

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    drafts = DraftStore(await SharedPreferences.getInstance());
    server = FakeServer()..addChannel(channel, messages: 45);
    unauthorizedCalls = 0;
    repository = repoFor('alice');
  });

  group('история', () {
    test('страницы по 20 без дубликатов, по возрастанию', () async {
      final c = cubit();
      await c.load();
      expect(c.state.messages, hasLength(20));
      expect(ids(c).first, 26);
      expect(c.state.hasMore, isTrue);

      await c.loadOlder();
      await c.loadOlder();
      expect(ids(c), List.generate(45, (i) => i + 1));
      expect(c.state.hasMore, isFalse);

      // Конец истории: больше запросов нет.
      final before = server.calls['channel'];
      await c.loadOlder();
      expect(server.calls['channel'], before);
    });

    test('ошибка подгрузки не убирает загруженные сообщения', () async {
      final c = cubit();
      await c.load();
      server.failNext['channel'] = offline;
      await c.loadOlder();
      expect(c.state.messages, hasLength(20));
      expect(c.state.olderError, isA<NetworkException>());
      expect(c.state.loadingOlder, isFalse);

      await c.loadOlder();
      expect(c.state.messages, hasLength(40));
      expect(c.state.olderError, isNull);
    });

    test('ошибка первой загрузки и повтор', () async {
      server.failNext['channel'] = 503;
      final c = cubit();
      await c.load();
      expect(c.state.status, ChatStatus.error);
      expect(c.state.error, isA<ServerException>());
      await c.load();
      expect(c.state.status, ChatStatus.ready);
    });

    test('обновление подтягивает новые без дублей; ошибка обновления сохраняет данные', () async {
      final c = cubit();
      await c.load();
      for (var i = 0; i < 25; i++) {
        server.post(channel, 'bob', 'new $i');
      }
      expect(await c.refresh(), isNull);
      expect(c.state.messages, hasLength(45));
      expect(ids(c).toSet(), hasLength(45));

      server.failNext['channel'] = offline;
      expect(await c.refresh(), isA<NetworkException>());
      expect(c.state.messages, hasLength(45));
    });
  });

  group('отправка', () {
    test(
      'успех: связь с id сервера, черновик очищен, при обновлении нет дубля',
      () async {
        final c = cubit();
        await c.load();
        c.updateDraft('hello');
        await c.send();

        expect(c.state.outgoing, isEmpty);
        final mine = c.state.messages.where((m) => m.from == 'alice').toList();
        expect(mine, hasLength(1));
        expect(c.state.confirmedIds, contains(mine.single.id));
        expect(c.state.draft, '');
        expect(drafts.draft('alice', channel), '');
        expect(drafts.outbox('alice', channel), isEmpty);

        await c.refresh();
        expect(c.state.messages.where((m) => m.from == 'alice'), hasLength(1));
      },
    );

    test(
      'сервер не вернул id: сообщение связывается при обновлении истории',
      () async {
        server.returnIdOnSend = false;
        final c = cubit();
        await c.load();
        c.updateDraft('no id');
        await c.send();
        expect(c.state.outgoing, isEmpty);
        final mine = c.state.messages.where((m) => m.from == 'alice');
        expect(mine, hasLength(1));
        expect(c.state.confirmedIds, contains(mine.single.id));
      },
    );

    test('пробелы и переносы строк не отправляются', () async {
      final c = cubit();
      await c.load();
      c.updateDraft('  \n\t ');
      await c.send();
      expect(server.calls['messages'], isNull);
    });

    test(
      'повторное нажатие во время отправки не создаёт второй запрос',
      () async {
        final c = cubit();
        await c.load();
        server.gates['messages'] = Completer();
        c.updateDraft('once');
        final first = c.send();
        c.updateDraft('typed while sending');
        final second = c.send();
        server.gates.remove('messages')!.complete();
        await Future.wait([first, second]);
        expect(server.calls['messages'], 1);
      },
    );

    test('новый текст, набранный во время отправки, сохраняется', () async {
      final c = cubit();
      await c.load();
      server.gates['messages'] = Completer();
      c.updateDraft('first');
      final sending = c.send();
      await pumpEventQueue();
      expect(c.state.outgoing.single.status, OutgoingStatus.sending);
      c.updateDraft('second');
      server.gates.remove('messages')!.complete();
      await sending;
      expect(c.state.draft, 'second');
      expect(drafts.draft('alice', channel), 'second');
    });

    test('сбой сети: текст не теряется, авто-повтора нет, ручной повтор обновляет тот же элемент', () async {
      final c = cubit();
      await c.load();
      server.failNext['messages'] = offline;
      c.updateDraft('offline text');
      await c.send();

      expect(server.calls['messages'], 1);
      final item = c.state.outgoing.single;
      expect(item.status, OutgoingStatus.uncertain);
      expect(item.text, 'offline text');
      expect(drafts.outbox('alice', channel).single.text, 'offline text');

      await pumpEventQueue();
      expect(
        server.calls['messages'],
        1,
        reason: 'никаких автоматических повторов',
      );

      await c.retry(item.localId);
      expect(server.calls['messages'], 2);
      expect(c.state.outgoing, isEmpty);
      expect(
        server.texts(channel).where((t) => t == 'offline text'),
        hasLength(1),
      );
      expect(c.state.messages.where((m) => m.from == 'alice'), hasLength(1));
      expect(drafts.outbox('alice', channel), isEmpty);
    });

    test('ответ 500 тоже даёт неопределённый результат', () async {
      final c = cubit();
      await c.load();
      server.failNext['messages'] = 500;
      c.updateDraft('maybe');
      await c.send();
      expect(c.state.outgoing.single.status, OutgoingStatus.uncertain);
    });

    test('«В редактор» возвращает текст и убирает элемент', () async {
      final c = cubit();
      await c.load();
      server.failNext['messages'] = offline;
      c.updateDraft('lost?');
      await c.send();
      c.updateDraft('more');
      await c.returnToEditor(c.state.outgoing.single.localId);
      expect(c.state.outgoing, isEmpty);
      expect(c.state.draft, 'lost?\nmore');
      expect(drafts.outbox('alice', channel), isEmpty);
    });

    test(
      'после перезапуска неподтверждённое сообщение восстанавливается',
      () async {
        final c = cubit();
        await c.load();
        server.failNext['messages'] = offline;
        c.updateDraft('survive restart');
        await c.send();
        await c.close();

        final restarted = cubit();
        expect(restarted.state.outgoing.single.text, 'survive restart');
        expect(
          restarted.state.outgoing.single.status,
          OutgoingStatus.uncertain,
        );
      },
    );

    test(
      '401 при отправке завершает сессию, текст остаётся в исходящих',
      () async {
        final c = cubit();
        await c.load();
        server.rejectAllTokens = true;
        c.updateDraft('expired');
        await c.send();
        expect(unauthorizedCalls, 1);
        expect(drafts.outbox('alice', channel).single.text, 'expired');
      },
    );
  });

  group('черновики', () {
    test('восстанавливаются и разделены по пользователям и чатам', () async {
      cubit().updateDraft('alice draft');
      ChatCubit(
        channel: 'other@channel',
        repository: repository,
        drafts: drafts,
      ).updateDraft('other chat');
      await pumpEventQueue();

      expect(cubit().state.draft, 'alice draft');
      expect(
        ChatCubit(
          channel: 'other@channel',
          repository: repository,
          drafts: drafts,
        ).state.draft,
        'other chat',
      );
      expect(cubit(repo: repoFor('bob')).state.draft, '');
    });
  });

  test('после закрытия сессии ответ не попадает в состояние', () async {
    final c = cubit();
    server.gates['channel'] = Completer();
    final loading = c.load();
    repository.close();
    server.gates.remove('channel')!.complete();
    await loading;
    expect(c.state.messages, isEmpty);
    expect(c.state.status, ChatStatus.loading);
  });
}
