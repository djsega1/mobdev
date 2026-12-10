import 'dart:async';

import 'package:chat_app/data/account_store.dart';
import 'package:chat_app/data/chat_repository.dart';
import 'package:chat_app/data/models.dart';
import 'package:chat_app/logic/messages_cubit.dart';
import 'package:chat_app/logic/outbox_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_server.dart';
import 'fakes.dart';

const news = 'news@channel';
const cats = 'cats@channel';

void main() {
  late FakeServer server;
  late MemoryFileStore files;
  late FakeNetwork network;
  late ChatRepository repository;
  late MessagesCubit messages;
  late OutboxCubit outbox;
  var unauthorized = 0;

  ChatRepository login() {
    server.tokens['t'] = 'alice';
    return ChatRepository(
      api: server.api(),
      session: const Session(user: 'alice', token: 't'),
      onUnauthorized: (_) => unauthorized++,
    );
  }

  /// Сессия поверх тех же файлов: новый запуск или повторный вход.
  Future<void> startSession() async {
    final store = AccountStorage(files).open('alice');
    repository = login();
    messages = MessagesCubit(
      repository: repository,
      store: store,
      notifier: FakeNotifier(),
      openChannel: () => null,
    );
    outbox = OutboxCubit(
      repository: repository,
      store: store,
      messages: messages,
      network: network,
    );
    await outbox.ready;
  }

  List<QueueStatus> statuses() => [
    for (final m in outbox.state.items) m.status,
  ];

  Future<List<QueuedMessage>> savedQueue() =>
      AccountStorage(files).open('alice').loadQueue();

  setUp(() async {
    server = FakeServer()
      ..addChannel(news, messages: 5)
      ..addChannel(cats, messages: 5);
    files = MemoryFileStore();
    network = FakeNetwork();
    unauthorized = 0;
    await startSession();
    await messages.open(news);
  });

  test(
    'без сети сообщение в очереди; со связью уходит, в истории одна копия',
    () async {
      network.online = false;
      await outbox.enqueue(news, 'offline');
      expect(statuses(), [QueueStatus.queued]);
      expect(server.calls['messages'], isNull);

      network.online = true;
      outbox.kick();
      await pumpEventQueue();
      expect(outbox.state.items, isEmpty);
      expect(await savedQueue(), isEmpty);
      final mine = messages
          .history(news)
          .messages
          .where((m) => m.from == 'alice');
      expect(mine, hasLength(1), reason: 'после обновления истории нет дубля');
      expect(messages.state.sentIds, contains(mine.single.id));
    },
  );

  test('в канале по одному в порядке добавления', () async {
    network.online = false;
    for (final text in ['a', 'b', 'c']) {
      await outbox.enqueue(news, text);
    }
    network.online = true;
    outbox.kick();
    await pumpEventQueue();
    expect(server.texts(news).skip(5), ['a', 'b', 'c']);
  });

  test('«Отправляется» сохраняется до запроса; после перезапуска — «Не удалось подтвердить»', () async {
    server.gates['messages'] = Completer();
    await outbox.enqueue(news, 'in flight');
    await pumpEventQueue();
    expect(statuses(), [QueueStatus.sending]);
    expect((await savedQueue()).single.status, QueueStatus.sending);

    // Приложение «закрылось» посреди запроса.
    await outbox.close();
    await startSession();
    expect(statuses(), [QueueStatus.uncertain]);
    server.gates.remove('messages')!.complete();
  });

  test(
    'неподтверждённое ждёт решения и держит свой канал, другой канал не ждёт',
    () async {
      server.failNext['messages'] = lostResponse;
      await outbox.enqueue(news, 'lost');
      await outbox.enqueue(news, 'next');
      await outbox.enqueue(cats, 'other channel');
      await pumpEventQueue();

      expect(outbox.state.forChannel(news).map((m) => m.status), [
        QueueStatus.uncertain,
        QueueStatus.queued,
      ]);
      expect(outbox.state.forChannel(cats), isEmpty);
      expect(server.texts(cats).last, 'other channel');
      expect(server.texts(news), isNot(contains('next')));

      await outbox.retry(outbox.state.items.first.localId);
      await pumpEventQueue();
      expect(outbox.state.items, isEmpty);
      expect(server.texts(news).skip(5), ['lost', 'next']);
    },
  );

  test(
    'неподтверждённое можно убрать: следующее уходит, сервер не трогается',
    () async {
      server.failNext['messages'] = lostResponse;
      await outbox.enqueue(news, 'lost');
      await outbox.enqueue(news, 'next');
      await pumpEventQueue();
      final sent = server.calls['messages'];

      expect(await outbox.remove(outbox.state.items.first.localId), isTrue);
      await pumpEventQueue();
      expect(outbox.state.items, isEmpty);
      expect(server.calls['messages'], sent! + 1);
      expect(server.texts(news).last, 'next');
    },
  );

  test('сервер отклонил (4xx): статус «отклонено», канал ждёт', () async {
    server.failNext['messages'] = 400;
    await outbox.enqueue(news, 'bad');
    await outbox.enqueue(news, 'next');
    await pumpEventQueue();
    expect(statuses(), [QueueStatus.failed, QueueStatus.queued]);
  });

  test('изменить и отменить можно, только пока отправка не началась', () async {
    network.online = false;
    await outbox.enqueue(news, 'draft');
    final id = outbox.state.items.single.localId;
    expect(await outbox.edit(id, 'edited'), isTrue);
    expect((await savedQueue()).single.text, 'edited');

    network.online = true;
    server.gates['messages'] = Completer();
    outbox.kick();
    await pumpEventQueue();
    expect(await outbox.edit(id, 'too late'), isFalse);
    expect(await outbox.remove(id), isFalse);
    server.gates.remove('messages')!.complete();
    await pumpEventQueue();
    expect(server.texts(news).last, 'edited');
  });

  test('отмена в очереди удаляет только локальную копию', () async {
    network.online = false;
    await outbox.enqueue(news, 'never');
    expect(await outbox.remove(outbox.state.items.single.localId), isTrue);
    expect(await savedQueue(), isEmpty);
    network.online = true;
    outbox.kick();
    await pumpEventQueue();
    expect(server.texts(news), isNot(contains('never')));
  });

  test(
    '401: сообщение остаётся в очереди и уходит после повторного входа',
    () async {
      server.rejectAllTokens = true;
      await outbox.enqueue(news, 'after login');
      await pumpEventQueue();
      expect(unauthorized, 1);
      expect((await savedQueue()).single.status, QueueStatus.queued);

      // Сессия завершилась; пользователь вошёл в тот же аккаунт.
      repository.close();
      await outbox.close();
      server.rejectAllTokens = false;
      await startSession();
      await pumpEventQueue();
      expect(outbox.state.items, isEmpty);
      expect(server.texts(news).last, 'after login');
    },
  );

  test('очереди разных аккаунтов раздельны', () async {
    network.online = false;
    await outbox.enqueue(news, 'alice only');
    final bobStore = AccountStorage(files).open('bob');
    expect(await bobStore.loadQueue(), isEmpty);
  });
}
