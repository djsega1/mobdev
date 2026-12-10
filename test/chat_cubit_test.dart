import 'package:chat_app/data/account_store.dart';
import 'package:chat_app/data/chat_repository.dart';
import 'package:chat_app/data/draft_store.dart';
import 'package:chat_app/data/models.dart';
import 'package:chat_app/logic/chat_cubit.dart';
import 'package:chat_app/logic/messages_cubit.dart';
import 'package:chat_app/logic/outbox_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_server.dart';
import 'fakes.dart';

void main() {
  const channel = 'news@channel';
  late FakeServer server;
  late DraftStore drafts;
  late FakeNetwork network;
  late OutboxCubit outbox;

  OutboxCubit outboxFor(String user) {
    server.tokens['token-$user'] = user;
    final repository = ChatRepository(
      api: server.api(),
      session: Session(user: user, token: 'token-$user'),
      onUnauthorized: (_) {},
    );
    final store = AccountStorage(MemoryFileStore()).open(user);
    return OutboxCubit(
      repository: repository,
      store: store,
      network: network,
      messages: MessagesCubit(
        repository: repository,
        store: store,
        notifier: FakeNotifier(),
        openChannel: () => null,
      ),
    );
  }

  ChatCubit chat({String user = 'alice', String to = channel}) =>
      ChatCubit(channel: to, user: user, drafts: drafts, outbox: outbox);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    drafts = DraftStore(await SharedPreferences.getInstance());
    server = FakeServer()..addChannel(channel, messages: 3);
    network = FakeNetwork()..online = false;
    outbox = outboxFor('alice');
  });

  test('отправка ставит текст в очередь и очищает черновик', () async {
    final c = chat()..updateDraft('hello');
    await c.send();
    expect(outbox.state.items.single.text, 'hello');
    expect(outbox.state.items.single.status, QueueStatus.queued);
    expect(c.state.draft, '');
    expect(drafts.draft('alice', channel), '');
  });

  test('пробелы и переносы строк не отправляются', () async {
    final c = chat()..updateDraft('  \n\t ');
    await c.send();
    expect(outbox.state.items, isEmpty);
  });

  test('двойное нажатие ставит в очередь одно сообщение', () async {
    final c = chat()..updateDraft('once');
    await Future.wait([c.send(), c.send()]);
    expect(outbox.state.items, hasLength(1));
  });

  test('текст, набранный во время постановки в очередь, сохраняется', () async {
    final c = chat()..updateDraft('first');
    final sending = c.send();
    c.updateDraft('second');
    await sending;
    expect(c.state.draft, 'second');
    expect(drafts.draft('alice', channel), 'second');
  });

  test(
    '«В редактор» убирает сообщение из очереди и возвращает текст',
    () async {
      network.online = true;
      server.failNext['messages'] = lostResponse;
      final c = chat()..updateDraft('lost?');
      await c.send();
      await pumpEventQueue();
      c.updateDraft('more');
      final item = outbox.state.items.single;
      expect(item.status, QueueStatus.uncertain);
      await c.moveToEditor(item.localId, item.text);
      expect(outbox.state.items, isEmpty);
      expect(c.state.draft, 'lost?\nmore');
    },
  );

  test('черновики разделены по пользователям и чатам', () async {
    chat().updateDraft('alice draft');
    chat(to: 'other@channel').updateDraft('other chat');
    await pumpEventQueue();
    expect(chat().state.draft, 'alice draft');
    expect(chat(to: 'other@channel').state.draft, 'other chat');
    expect(chat(user: 'bob').state.draft, '');
  });
}
