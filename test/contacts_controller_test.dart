import 'package:contacts_app/data/contacts_repository.dart';
import 'package:contacts_app/logic/contacts_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_repository.dart';

List<String> names(ContactsController c) => c.contacts.map((e) => e.name).toList();

void main() {
  group('доступ', () {
    test('доступ есть — контакты загружаются и сортируются по имени', () async {
      final repo = FakeRepository(contacts: sampleContacts());
      final c = ContactsController(repo);
      await c.start();
      expect(c.status, ContactsStatus.loaded);
      expect(names(c), ['Анна', 'Аркадий', 'Борис', 'Вера']);
      expect(repo.loadCount, 1);
    });

    test('отказ отличается от пустой адресной книги', () async {
      final denied = ContactsController(
        FakeRepository(contacts: sampleContacts(), access: AccessStatus.denied),
      );
      await denied.start();
      expect(denied.status, ContactsStatus.denied);

      final empty = ContactsController(FakeRepository());
      await empty.start();
      expect(empty.status, ContactsStatus.loaded);
      expect(empty.totalCount, 0);
    });

    test('повторный запрос после отказа загружает контакты', () async {
      final repo = FakeRepository(contacts: sampleContacts(), access: AccessStatus.denied);
      final c = ContactsController(repo);
      await c.start();
      repo.requestResult = AccessStatus.granted;
      await c.requestAccess();
      expect(c.status, ContactsStatus.loaded);
      expect(repo.requestCount, 2);
    });

    test('запрос больше недоступен — кнопка открывает настройки', () async {
      final repo = FakeRepository(access: AccessStatus.permanentlyDenied);
      final c = ContactsController(repo);
      await c.start();
      expect(c.status, ContactsStatus.permanentlyDenied);
      await c.requestAccess();
      expect(repo.settingsCount, 1);
      expect(repo.requestCount, 1);
    });

    test('ошибка чтения и повтор', () async {
      final repo = FakeRepository(contacts: sampleContacts())..failLoad = true;
      final c = ContactsController(repo);
      await c.start();
      expect(c.status, ContactsStatus.error);
      repo.failLoad = false;
      await c.requestAccess();
      expect(c.status, ContactsStatus.loaded);
    });
  });

  group('возврат в приложение', () {
    test('доступ выдан в настройках — контакты загружаются', () async {
      final repo = FakeRepository(
        contacts: sampleContacts(),
        access: AccessStatus.permanentlyDenied,
      );
      final c = ContactsController(repo);
      await c.start();
      repo.access = AccessStatus.granted;
      await c.onResume();
      expect(c.status, ContactsStatus.loaded);
      expect(repo.loadCount, 1);
    });

    test('доступ не менялся — повторной загрузки нет', () async {
      final repo = FakeRepository(contacts: sampleContacts());
      final c = ContactsController(repo);
      await c.start();
      await c.onResume();
      await c.onResume();
      expect(repo.loadCount, 1);
    });

    test('доступ отозван — список очищается', () async {
      final repo = FakeRepository(contacts: sampleContacts());
      final c = ContactsController(repo);
      await c.start();
      repo.access = AccessStatus.denied;
      await c.onResume();
      expect(c.status, ContactsStatus.denied);
      expect(c.contacts, isEmpty);
    });
  });

  group('поиск и сортировка', () {
    late FakeRepository repo;
    late ContactsController c;

    setUp(() async {
      repo = FakeRepository(contacts: sampleContacts());
      c = ContactsController(repo);
      await c.start();
    });

    test('поиск по части имени без учёта регистра и без перечитывания книги', () {
      c.setQuery('а');
      expect(names(c), ['Анна', 'Аркадий', 'Вера']);
      c.setQuery('АР');
      expect(names(c), ['Аркадий']);
      c.setQuery('');
      expect(c.contacts.length, 4);
      expect(repo.loadCount, 1);
    });

    test('пустой результат поиска', () {
      c.setQuery('зз');
      expect(c.contacts, isEmpty);
      expect(c.totalCount, 4);
    });

    test('обратная сортировка сохраняется вместе с поиском', () {
      c.toggleSort();
      expect(names(c), ['Вера', 'Борис', 'Аркадий', 'Анна']);
      c.setQuery('а');
      expect(names(c), ['Вера', 'Аркадий', 'Анна']);
      c.toggleSort();
      expect(names(c), ['Анна', 'Аркадий', 'Вера']);
    });
  });
}
