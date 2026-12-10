import 'dart:async';

import 'package:chat_app/data/account_store.dart';
import 'package:chat_app/data/api_exceptions.dart';
import 'package:chat_app/data/chat_repository.dart';
import 'package:chat_app/data/models.dart';
import 'package:chat_app/logic/messages_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_server.dart';
import 'fakes.dart';

const news = 'news@channel';
const cats = 'cats@channel';

void main() {
  late FakeServer server;
  late MemoryFileStore files;
  late FakeNotifier notifier;
  late ChatRepository repository;
  String? openChannel;
  var now = 0;

  /// Новый экземпляр поверх тех же файлов — как после перезапуска приложения.
  MessagesCubit start() => MessagesCubit(
    repository: repository,
    store: AccountStorage(files).open('alice'),
    notifier: notifier,
    openChannel: () => openChannel,
    clock: () => DateTime.fromMillisecondsSinceEpoch(++now),
  );

  List<int> ids(MessagesCubit m, String channel) => [
    for (final message in m.history(channel).messages) message.id,
  ];

  setUp(() {
    server = FakeServer()
      ..addChannel(news, messages: 45)
      ..addChannel(cats, messages: 3);
    server.tokens['t'] = 'alice';
    files = MemoryFileStore();
    notifier = FakeNotifier();
    openChannel = null;
    repository = ChatRepository(
      api: server.api(),
      session: const Session(user: 'alice', token: 't'),
      onUnauthorized: (_) {},
    );
  });

  group('кэш', () {
    test('после перезапуска без сети сохранённая история видна, ошибка её не стирает', () async {
      final first = start();
      await first.open(news);
      expect(first.history(news).messages, hasLength(20));
      await first.close();

      server.offline = true;
      final restarted = start();
      final error = await restarted.open(news);
      final history = restarted.history(news);
      expect(error, isA<NetworkException>());
      expect(history.loaded, isTrue);
      expect(history.fromCache, isTrue);
      expect(history.refreshError, isA<NetworkException>());
      expect(history.messages, hasLength(20));

      server.offline = false;
      expect(await restarted.refresh(news), isNull);
      expect(restarted.history(news).fromCache, isFalse);
      expect(restarted.history(news).refreshError, isNull);
    });

    test('канал, который ещё не загружался, без сети не загружен', () async {
      server.offline = true;
      final m = start();
      await m.open(cats);
      expect(m.history(cats).loaded, isFalse);
      expect(m.history(cats).refreshError, isA<NetworkException>());
    });

    test('кэш и ответ сервера объединяются по id без дублей', () async {
      final first = start();
      await first.open(news);
      await first.loadOlder(news);
      await first.close();
      for (var i = 0; i < 5; i++) {
        server.post(news, 'bob', 'new $i');
      }

      final restarted = start();
      await restarted.open(news);
      final result = ids(restarted, news);
      expect(result, hasLength(45));
      expect(result.toSet(), hasLength(45));
      expect(result, orderedEquals([...result]..sort()));
      expect(result.last, server.channels[news]!.last['id']);
    });

    test('одновременные обновления канала — один запрос', () async {
      final m = start();
      await m.open(news);
      server.gates['channel'] = Completer();
      final before = server.calls['channel']!;
      final refreshes = [m.refresh(news), m.refresh(news), m.refresh(news)];
      server.gates.remove('channel')!.complete();
      await Future.wait(refreshes);
      expect(server.calls['channel'], before + 1);
    });

    test('на диске не больше 300 последних сообщений канала', () async {
      server.addChannel('big@channel', messages: 400);
      final m = start();
      await m.open('big@channel');
      while (m.history('big@channel').hasMore) {
        await m.loadOlder('big@channel');
      }
      expect(m.history('big@channel').messages, hasLength(400));
      await m.close();

      final restarted = start();
      await restarted.ready;
      await restarted.ensureLoaded('big@channel');
      final history = restarted.history('big@channel');
      expect(history.messages, hasLength(MessagesCubit.maxCachedMessages));
      expect(history.messages.last.id, ids(m, 'big@channel').last);
      expect(history.hasMore, isTrue);
    });

    test('история каналов сверх лимита удаляется по давности открытия, отметки остаются', () async {
      final channels = [
        for (var i = 0; i <= MessagesCubit.maxCachedChannels; i++) 'c$i',
      ];
      for (final c in channels) {
        server.addChannel(c, messages: 1);
      }
      final m = start();
      for (final c in channels) {
        await m.open(c);
      }
      final store = AccountStorage(files).open('alice');
      expect(m.state.metaOf('c0').cached, isFalse);
      expect(m.state.metaOf('c0').known, isTrue);
      expect(await store.loadHistory('c0'), isNull);
      expect(await store.loadHistory('c1'), isNotNull);
      expect(m.trackedChannels(channels), isNot(contains('c0')));
      expect(m.trackedChannels(channels), hasLength(30));
    });

    test(
      'слишком много новых сообщений: история с последней страницы',
      () async {
        final m = start();
        await m.open(news);
        for (var i = 0; i < 20 * MessagesCubit.maxRefreshPages + 1; i++) {
          server.post(news, 'bob', 'flood $i');
        }
        await m.refresh(news);
        final history = m.history(news);
        expect(history.messages, hasLength(20));
        expect(history.messages.last.id, server.channels[news]!.last['id']);
        expect(history.hasMore, isTrue);
      },
    );
  });

  group('непрочитанные', () {
    test('первая загрузка — не непрочитанные, новые — да, старые страницы — нет; прочтение переживает перезапуск', () async {
      final m = start();
      await m.open(news);
      expect(m.state.unread(news, 'alice'), 0);

      server.post(news, 'bob', 'b1');
      server.post(news, 'bob', 'b2');
      server.post(news, 'alice', 'own');
      await m.refresh(news);
      expect(m.state.unread(news, 'alice'), 2);

      await m.loadOlder(news);
      expect(m.state.unread(news, 'alice'), 2);

      await m.markRead(news);
      expect(m.state.unread(news, 'alice'), 0);
      await m.close();

      final restarted = start();
      await restarted.ready;
      await restarted.ensureLoaded(news);
      expect(restarted.state.unread(news, 'alice'), 0);
    });
  });

  group('уведомления', () {
    Future<MessagesCubit> withNotifications() async {
      final m = start();
      await m.ready;
      expect(await m.setNotificationsEnabled(true), isTrue);
      return m;
    }

    test('одно уведомление на канал за проверку с числом новых', () async {
      final m = await withNotifications();
      await m.open(news);
      for (var i = 0; i < 3; i++) {
        server.post(news, 'bob', 'n$i');
      }
      await m.refresh(news);
      expect(notifier.shown, [(user: 'alice', channel: news, count: 3)]);
    });

    test(
      'нет уведомлений о первой загрузке, своих, открытом и отключённом канале',
      () async {
        final m = await withNotifications();
        await m.open(news);
        expect(notifier.shown, isEmpty, reason: 'первая загрузка');

        server.post(news, 'alice', 'own');
        await m.refresh(news);
        expect(notifier.shown, isEmpty, reason: 'своё сообщение');

        openChannel = news;
        server.post(news, 'bob', 'while open');
        await m.refresh(news);
        expect(notifier.shown, isEmpty, reason: 'открытый чат');

        openChannel = null;
        await m.setMuted(news, true);
        server.post(news, 'bob', 'muted');
        await m.refresh(news);
        expect(notifier.shown, isEmpty, reason: 'канал без уведомлений');
        expect(m.state.unread(news, 'alice'), 2, reason: 'счётчик работает');
      },
    );

    test(
      'повторная загрузка тех же сообщений после перезапуска не уведомляет',
      () async {
        final m = await withNotifications();
        await m.open(news);
        server.post(news, 'bob', 'once');
        await m.refresh(news);
        expect(notifier.shown, hasLength(1));
        await m.close();

        // Кэш истории потерян: те же сообщения придут с сервера ещё раз.
        final store = AccountStorage(files).open('alice');
        await store.deleteHistory(news);
        final restarted = start();
        await restarted.open(news);
        await restarted.refresh(news);
        expect(notifier.shown, hasLength(1));
      },
    );

    test('прочтение убирает уведомление канала', () async {
      final m = await withNotifications();
      await m.open(news);
      server.post(news, 'bob', 'x');
      await m.refresh(news);
      expect(notifier.active, hasLength(1));
      await m.markRead(news);
      expect(notifier.active, isEmpty);
    });

    test(
      'отказ в разрешении: уведомления выключены, счётчики работают',
      () async {
        notifier.grant = false;
        final m = start();
        await m.ready;
        expect(await m.setNotificationsEnabled(true), isFalse);
        expect(m.state.notificationsEnabled, isFalse);

        await m.open(news);
        server.post(news, 'bob', 'x');
        await m.refresh(news);
        expect(m.state.unread(news, 'alice'), 1);
        expect(notifier.shown, isEmpty);
      },
    );

    test('настройки уведомлений переживают перезапуск', () async {
      final m = await withNotifications();
      await m.setMuted(cats, true);
      await m.close();

      final restarted = start();
      await restarted.ready;
      expect(restarted.state.notificationsEnabled, isTrue);
      expect(restarted.state.metaOf(cats).muted, isTrue);
    });
  });
}
