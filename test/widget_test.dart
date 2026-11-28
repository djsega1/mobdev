import 'package:contacts_app/data/contacts_repository.dart';
import 'package:contacts_app/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_repository.dart';

const portrait = Size(400, 800);
const landscape = Size(800, 400);

Future<void> pumpApp(WidgetTester tester, FakeRepository repo, {Size size = portrait}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.localesTestValue = const [Locale('ru')];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  await tester.pumpWidget(ContactsApp(repository: repo));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('список: имя, основной номер и признак email', (tester) async {
    await pumpApp(tester, FakeRepository(contacts: sampleContacts()));
    expect(find.text('Найдено: 4'), findsOneWidget);
    expect(find.text('+7 900 000-00-01'), findsOneWidget);
    expect(find.text('Нет номера телефона'), findsNWidgets(2));
    expect(find.byIcon(Icons.email_outlined), findsNWidgets(2));
  });

  testWidgets('нет доступа — кнопка повторного запроса, затем настройки', (tester) async {
    // Первый отказ: запрос ещё можно повторить.
    final repo = FakeRepository(contacts: sampleContacts(), access: AccessStatus.denied);
    await pumpApp(tester, repo);
    expect(find.text('Запросить доступ'), findsOneWidget);

    // Второй отказ: система больше не спросит.
    repo.requestResult = AccessStatus.permanentlyDenied;
    await tester.tap(find.text('Запросить доступ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Открыть настройки'));
    await tester.pumpAndSettle();
    expect(repo.settingsCount, 1);

    // Пользователь разрешил доступ в настройках и вернулся.
    repo.access = AccessStatus.granted;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Найдено: 4'), findsOneWidget);
  });

  testWidgets('пустая адресная книга', (tester) async {
    await pumpApp(tester, FakeRepository());
    expect(find.text('Адресная книга пуста'), findsOneWidget);
  });

  testWidgets('детали контакта и возврат без повторной загрузки', (tester) async {
    final repo = FakeRepository(contacts: sampleContacts());
    await pumpApp(tester, repo);
    await tester.tap(find.text('Анна'));
    await tester.pumpAndSettle();
    expect(find.text('+7 900 000-00-11'), findsOneWidget);
    expect(find.text('anna@mail.ru'), findsOneWidget);
    expect(find.text('ИТМО'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Найдено: 4'), findsOneWidget);
    expect(repo.loadCount, 1);
  });

  testWidgets('поиск, пустой результат и сортировка переживают поворот', (tester) async {
    final repo = FakeRepository(contacts: sampleContacts());
    await pumpApp(tester, repo);

    await tester.enterText(find.byType(TextField), 'зз');
    await tester.pump();
    expect(find.text('Ничего не найдено'), findsOneWidget);
    expect(find.text('Найдено: 0'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'а');
    await tester.tap(find.text('А–Я'));
    await tester.pump();
    expect(find.text('Я–А'), findsOneWidget);
    expect(find.text('Найдено: 3'), findsOneWidget);

    tester.view.physicalSize = landscape;
    await tester.pumpAndSettle();
    tester.view.physicalSize = portrait;
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextField, 'а'), findsOneWidget);
    expect(find.text('Я–А'), findsOneWidget);
    final first = tester.getTopLeft(find.text('Вера')).dy;
    final last = tester.getTopLeft(find.text('Анна')).dy;
    expect(first, lessThan(last));
    expect(repo.loadCount, 1);
  });
}
