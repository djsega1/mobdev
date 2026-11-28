// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appTitle => 'Контакты';

  @override
  String get loading => 'Загрузка контактов…';

  @override
  String get searchHint => 'Поиск по имени';

  @override
  String get clearSearch => 'Очистить поиск';

  @override
  String foundCount(int count) {
    return 'Найдено: $count';
  }

  @override
  String get sortAscending => 'А–Я';

  @override
  String get sortDescending => 'Я–А';

  @override
  String get sortTooltip => 'Изменить порядок сортировки';

  @override
  String get noName => 'Без имени';

  @override
  String get noPhone => 'Нет номера телефона';

  @override
  String get hasEmail => 'Есть email';

  @override
  String get emptyAddressBook => 'Адресная книга пуста';

  @override
  String get emptySearch => 'Ничего не найдено';

  @override
  String get accessDenied =>
      'Нет доступа к контактам. Разрешите доступ, чтобы увидеть адресную книгу.';

  @override
  String get accessPermanentlyDenied =>
      'Доступ к контактам запрещён. Система больше не покажет запрос, поэтому разрешите доступ в настройках приложения.';

  @override
  String get requestAccess => 'Запросить доступ';

  @override
  String get openSettings => 'Открыть настройки';

  @override
  String get loadError => 'Не удалось прочитать контакты';

  @override
  String get retry => 'Повторить';

  @override
  String get phones => 'Телефоны';

  @override
  String get emails => 'Email';

  @override
  String get organization => 'Организация';

  @override
  String get addresses => 'Адреса';

  @override
  String get websites => 'Сайты';

  @override
  String get dates => 'Даты';

  @override
  String get notes => 'Заметки';
}
