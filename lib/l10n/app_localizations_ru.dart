// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appTitle => 'Каналы';

  @override
  String get loginTitle => 'Вход';

  @override
  String get loginField => 'Логин';

  @override
  String get passwordField => 'Пароль';

  @override
  String get showPassword => 'Показать пароль';

  @override
  String get hidePassword => 'Скрыть пароль';

  @override
  String get loginButton => 'Войти';

  @override
  String get errorEmptyFields => 'Введите логин и пароль';

  @override
  String get errorInvalidCredentials => 'Неверный логин или пароль';

  @override
  String get errorNetwork => 'Не удалось связаться с сервером';

  @override
  String get errorServer => 'Сервис временно недоступен';

  @override
  String get sessionExpired => 'Сессия истекла. Войдите снова';

  @override
  String get channelsTitle => 'Каналы';

  @override
  String get logout => 'Выйти';

  @override
  String get logoutTitle => 'Выйти из аккаунта?';

  @override
  String get logoutBody =>
      'Черновики и неотправленные сообщения на этом устройстве будут удалены.';

  @override
  String get cancel => 'Отмена';

  @override
  String get channelsEmpty => 'Каналов пока нет';

  @override
  String get retry => 'Повторить';

  @override
  String get refresh => 'Обновить';

  @override
  String get selectChat => 'Выберите чат';

  @override
  String get closeChat => 'Закрыть чат';

  @override
  String get messagesEmpty => 'Сообщений пока нет';

  @override
  String get loadOlder => 'Загрузить предыдущие';

  @override
  String get loadOlderFailed => 'Не удалось загрузить предыдущие сообщения';

  @override
  String get historyStart => 'Начало переписки';

  @override
  String get messageHint => 'Сообщение';

  @override
  String get send => 'Отправить';

  @override
  String get statusSending => 'Отправляется…';

  @override
  String get statusSent => 'Отправлено';

  @override
  String get statusUncertain => 'Не удалось подтвердить отправку';

  @override
  String get retrySend => 'Повторить';

  @override
  String get returnToEditor => 'В редактор';

  @override
  String get retryDialogTitle => 'Отправить ещё раз?';

  @override
  String get retryDialogBody =>
      'Сервер мог уже получить это сообщение. Повторная отправка может создать дубликат.';

  @override
  String get retryDialogConfirm => 'Всё равно отправить';

  @override
  String imageFrom(String sender) {
    return 'Картинка от $sender';
  }

  @override
  String get openImageHint => 'Открыть на весь экран';

  @override
  String get imageLoadFailed => 'Не удалось загрузить картинку';

  @override
  String get closeImage => 'Закрыть картинку';
}
