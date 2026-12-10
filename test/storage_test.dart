import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:chat_app/data/account_store.dart';
import 'package:chat_app/data/api_exceptions.dart';
import 'package:chat_app/data/file_store.dart';
import 'package:chat_app/data/image_store.dart';
import 'package:chat_app/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  group('IoFileStore', () {
    late Directory dir;

    setUp(() async => dir = await Directory.systemTemp.createTemp('chat'));
    tearDown(() => dir.delete(recursive: true));

    test('запись целиком и по порядку, без временных файлов', () async {
      final files = IoFileStore(dir);
      final writes = [
        for (var i = 0; i < 20; i++) files.write('a/b.json', utf8.encode('$i')),
      ];
      await Future.wait(writes);
      expect(utf8.decode((await files.read('a/b.json'))!), '19');
      expect(
        dir.listSync(recursive: true).where((f) => f.path.endsWith('.tmp')),
        isEmpty,
      );
    });

    test(
      'удаление аккаунта ждёт начатые записи, закрытое хранилище не пишет',
      () async {
        final files = IoFileStore(dir);
        final accounts = AccountStorage(files);
        final store = accounts.open('alice');
        final pending = store.saveChannels(['x@channel']);
        await accounts.wipe('alice');
        await pending;
        await store.saveChannels(['late@channel']);
        expect(
          await Directory('${dir.path}/${AccountStore.accountDir('alice')}')
              .exists(),
          isFalse,
        );
      },
    );
  });

  group('ImageStore', () {
    late MemoryFileStore files;
    late Set<String> offline;
    late Map<String, int> downloads;
    var now = 0;

    ImageStore images({int thumbLimit = 10}) => ImageStore(
      store: AccountStorage(files).open('alice'),
      thumbLimit: thumbLimit,
      download: (kind, path) async {
        if (offline.contains(path)) {
          throw const NetworkException('offline', requestSent: false);
        }
        downloads[path] = (downloads[path] ?? 0) + 1;
        return Uint8List.fromList(utf8.encode(path));
      },
      clock: () => DateTime.fromMillisecondsSinceEpoch(++now),
    );

    setUp(() {
      files = MemoryFileStore();
      offline = {};
      downloads = {};
    });

    test('повторная загрузка берётся из памяти, без сети — с диска', () async {
      final first = images();
      await first.load(ImageKind.thumb, 'img1');
      await first.load(ImageKind.thumb, 'img1');
      expect(downloads['img1'], 1);

      offline.add('img1');
      final restarted = images();
      expect(
        utf8.decode(await restarted.load(ImageKind.thumb, 'img1')),
        'img1',
      );
      await expectLater(
        restarted.load(ImageKind.full, 'img1'),
        throwsA(isA<NetworkException>()),
        reason: 'полной картинки на устройстве нет',
      );
    });

    test(
      'сверх лимита удаляются картинки, к которым дольше не обращались',
      () async {
        // Лимит 10 байт, каждая картинка — 4 байта: на диске помещаются две.
        final cache = images();
        await cache.load(ImageKind.thumb, 'aaaa');
        await cache.load(ImageKind.thumb, 'bbbb');

        // После перезапуска обращение к aaaa (с диска) делает её свежей.
        final restarted = images();
        await restarted.load(ImageKind.thumb, 'aaaa');
        await restarted.load(ImageKind.thumb, 'cccc');

        expect(await restarted.isStored(ImageKind.thumb, 'aaaa'), isTrue);
        expect(await restarted.isStored(ImageKind.thumb, 'bbbb'), isFalse);
        expect(await restarted.isStored(ImageKind.thumb, 'cccc'), isTrue);
        expect(await restarted.storedBytes(ImageKind.thumb), 8);
      },
    );
  });
}
