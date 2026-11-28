# Лабораторная работа №2 — «Контакты» (Flutter)

Приложение показывает контакты устройства, ищет по имени и сортирует их по алфавиту в обе стороны.
Для чтения адресной книги и запроса разрешения используется плагин
[`flutter_contacts`](https://pub.dev/packages/flutter_contacts).

Установка Flutter, Android SDK и эмулятора описана в README ветки `flutter-lab-1`.

## Запуск

```bash
flutter pub get                       # зависимости (заодно генерирует lib/l10n/app_localizations*.dart)
flutter emulators --launch Pixel_8    # эмулятор Android
flutter run                           # собрать и запустить
flutter test                          # тесты
flutter analyze                       # статический анализ
```

В VS Code: выбрать устройство в статус-баре и нажать **F5**.

### Тестовые контакты на эмуляторе

В чистом эмуляторе контактов нет. Их можно добавить в приложении «Контакты» или через adb:

```bash
adb shell content insert --uri content://com.android.contacts/raw_contacts \
  --bind account_type:s: --bind account_name:s:
id=$(adb shell content query --uri content://com.android.contacts/raw_contacts --projection _id \
  | tail -1 | sed 's/.*_id=//' | tr -d '\r')
adb shell "content insert --uri content://com.android.contacts/data --bind raw_contact_id:i:$id \
  --bind mimetype:s:vnd.android.cursor.item/name --bind data1:s:'Anna Ivanova'"
adb shell "content insert --uri content://com.android.contacts/data --bind raw_contact_id:i:$id \
  --bind mimetype:s:vnd.android.cursor.item/phone_v2 --bind data1:s:'+79000000001' --bind data2:i:2"
```

### Сценарии для защиты

| Что показать | Как |
|---|---|
| Отказ в доступе | Первый запуск → «Не разрешать». Появится «Запросить доступ» |
| Запрос больше недоступен | Ещё раз «Запросить доступ» → «Не разрешать». Кнопка сменится на «Открыть настройки» |
| Возврат из настроек | «Открыть настройки» → Разрешения → Контакты → Разрешить → назад. Список загрузится сам |
| Сбросить разрешение | `adb uninstall io.github.mobdev.contacts_app` или `adb shell pm revoke io.github.mobdev.contacts_app android.permission.READ_CONTACTS` |
| Русский язык | Язык системы или `adb shell cmd locale set-app-locales io.github.mobdev.contacts_app --locales ru` |
| Поворот | Кнопки ⟲ ⟳ эмулятора: поиск и сортировка сохраняются |

## Структура

```
lib/
  main.dart                          # MaterialApp, локализация, подключение репозитория
  data/contact_item.dart             # модель контакта, не зависит от плагина
  data/contacts_repository.dart      # интерфейс доступа к адресной книге + реализация на flutter_contacts
  logic/contacts_controller.dart     # состояние: статус доступа, список, поиск, сортировка
  ui/contacts_screen.dart            # список, поиск, сортировка, экраны состояний
  ui/contact_details_screen.dart     # детали контакта
  l10n/app_en.arb, app_ru.arb        # строки интерфейса (английский и русский)
  l10n/app_localizations*.dart       # сгенерировано из .arb командой flutter gen-l10n
l10n.yaml                            # настройки генерации локализации
test/
  fake_repository.dart               # адресная книга в памяти со счётчиком загрузок
  contacts_controller_test.dart      # доступ, возврат из настроек, поиск, сортировка, ошибки
  widget_test.dart                   # UI, детали, поворот экрана
android/app/src/main/AndroidManifest.xml   # разрешение READ_CONTACTS
android/app/src/main/res/values*/strings.xml # название приложения (en/ru)
ios/Runner/Info.plist                # NSContactsUsageDescription, список языков
ios/Runner/*.lproj/InfoPlist.strings # название и текст запроса доступа (en/ru)
```

Bundle ID: `io.github.mobdev.contacts_app` (Android) и `io.github.mobdev.contactsApp` (iOS).

## Как устроено

**Состояния.** `ContactsController.status` бывает одним из пяти: `loading`, `loaded`, `denied` (можно спросить ещё раз),
`permanentlyDenied` (система больше не спросит, остаются только настройки) и `error`. Пустая адресная книга — это
`loaded` с нулём контактов, поэтому её легко отличить от отказа в доступе.

**Разрешение.**
- При запуске вызывается `requestAccess()`. Если доступ уже есть, диалог не появляется.
- Android не умеет заранее сообщить, что пользователь запретил доступ навсегда. Это становится известно только
  по ответу на запрос (после второго отказа). Тогда кнопка меняется на «Открыть настройки».
- На iOS доступ запрещается навсегда после первого же отказа.
- Частичный доступ на iOS 18 (`limited`) считается выданным.

**Возврат из настроек.** `AppLifecycleListener` вызывает `onResume()`, а тот проверяет статус без диалога:
- доступ появился, а контакты не загружены → загружаем;
- доступ отозвали → очищаем список и показываем экран без доступа;
- ничего не изменилось → ничего не делаем.

Пока идёт системный запрос или загрузка, `onResume` ничего не делает: на Android закрытие системного диалога тоже
считается возвратом в приложение.

**Без лишних загрузок.**
- Контроллер создаётся один раз в `initState`. Перерисовка, поворот экрана и возврат с экрана деталей
  не пересоздают `State`, поэтому контакты не перечитываются.
- Все поля для деталей читаются одним запросом вместе со списком, поэтому экран деталей к адресной книге не обращается.
- Тесты проверяют, что `loadCount == 1`.

**Поиск и сортировка.**
- После загрузки список один раз сортируется по имени в нижнем регистре (`searchKey`).
- Поиск фильтрует этот список в памяти. Обратный порядок — тот же отфильтрованный список задом наперёд.
- Текст поиска хранится в `TextEditingController`, а направление сортировки — в контроллере.
  Оба живут в `State`, поэтому переживают поворот.

**Ленивый список.** `ListView.builder` строит только видимые строки.

**Системные области.** `AppBar` учитывает статус-бар, а `SafeArea(top: false)` — вырез камеры
в альбомной ориентации и навигационную панель снизу (Android 15+ рисует приложение под ней).

**Локализация.**
- Все строки интерфейса лежат в `lib/l10n/*.arb`, Flutter генерирует из них класс `AppLocalizations`.
- Строки, которые показывает сама система, лежат в ресурсах платформы:
  - Android: название приложения в `res/values*/strings.xml`;
  - iOS: название и текст запроса доступа в `InfoPlist.strings`.
