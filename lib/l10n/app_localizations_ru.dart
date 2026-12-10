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
      'Сохранённая переписка, черновики, очередь отправки и уведомления этого аккаунта на устройстве будут удалены.';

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

  @override
  String get staleChannels => 'Показан сохранённый список каналов';

  @override
  String get staleMessages => 'Показаны сохранённые сообщения';

  @override
  String get updating => 'Обновление…';

  @override
  String get chatNotLoaded => 'Этот чат ещё не загружен';

  @override
  String get chatNotLoadedHint =>
      'Подключитесь к интернету, чтобы загрузить сообщения.';

  @override
  String get imageNeedsInternet =>
      'Картинка не сохранена на устройстве. Чтобы её загрузить, нужен интернет.';

  @override
  String get thumbUnavailable => 'Превью недоступно без интернета';

  @override
  String get newMessages => 'Новые сообщения';

  @override
  String get notificationsEnable => 'Включить уведомления';

  @override
  String get notificationsDisable => 'Выключить уведомления';

  @override
  String get notificationsBlocked =>
      'Уведомления запрещены в настройках системы';

  @override
  String get notificationsOn => 'Уведомления включены';

  @override
  String get notificationsOff => 'Уведомления выключены';

  @override
  String get notificationsDenied =>
      'Нет разрешения на уведомления. Счётчики непрочитанного продолжают работать.';

  @override
  String get muteChannel => 'Не уведомлять о канале';

  @override
  String get unmuteChannel => 'Уведомлять о канале';

  @override
  String get channelMuted => 'Уведомления канала выключены';

  @override
  String get channelUnmuted => 'Уведомления канала включены';

  @override
  String unreadCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count непрочитанного',
      many: '$count непрочитанных',
      few: '$count непрочитанных',
      one: '$count непрочитанное',
    );
    return '$_temp0';
  }

  @override
  String notificationBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count нового сообщения',
      many: '$count новых сообщений',
      few: '$count новых сообщения',
      one: '$count новое сообщение',
    );
    return '$_temp0';
  }

  @override
  String get notificationChannelName => 'Новые сообщения';

  @override
  String get statusQueued => 'В очереди';

  @override
  String get statusFailed => 'Сервер отклонил сообщение';

  @override
  String get uncertainHint =>
      'Сервер мог уже принять сообщение. Проверьте переписку, прежде чем повторять.';

  @override
  String get queueWaits =>
      'Следующие сообщения канала ждут, пока вы решите, что делать с этим.';

  @override
  String get editQueued => 'Изменить';

  @override
  String get cancelQueued => 'Отменить';

  @override
  String get removeFromQueue => 'Убрать';

  @override
  String get editTitle => 'Изменить сообщение';

  @override
  String get save => 'Сохранить';

  @override
  String get editTooLate => 'Отправка уже началась, изменить сообщение нельзя';

  @override
  String get removeTitle => 'Убрать из очереди?';

  @override
  String get removeBody =>
      'Сообщение исчезнет только с этого устройства. Если сервер его уже принял, оно останется в переписке.';

  @override
  String loginToOpen(String user, String channel) {
    return 'Войдите как $user, чтобы открыть канал $channel';
  }
}
