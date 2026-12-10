import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../data/models.dart';
import '../l10n/app_localizations.dart';

/// Локальные уведомления о новых сообщениях.
abstract interface class Notifier {
  /// Нажатия на уведомления, пока приложение запущено.
  Stream<NotificationTarget> get taps;

  Future<bool> hasPermission();

  /// Системный запрос разрешения. true — уведомления разрешены.
  Future<bool> requestPermission();

  /// Одно уведомление на канал: повторное заменяет предыдущее.
  Future<void> showNewMessages({
    required String user,
    required String channel,
    required int count,
  });

  Future<void> cancelChannel(String user, String channel);

  /// Убирает доставленные уведомления аккаунта (при выходе).
  Future<void> cancelUser(String user);
}

/// [Notifier] на flutter_local_notifications.
class LocalNotifier implements Notifier {
  LocalNotifier._(this._plugin);

  final FlutterLocalNotificationsPlugin _plugin;
  final _taps = StreamController<NotificationTarget>.broadcast();

  /// Инициализирует плагин. Второе значение — уведомление, нажатием на которое
  /// запустили приложение.
  static Future<(LocalNotifier, NotificationTarget?)> create() async {
    final plugin = FlutterLocalNotificationsPlugin();
    final notifier = LocalNotifier._(plugin);
    NotificationTarget? launchTarget;
    try {
      await plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          // Разрешение спрашиваем, только когда пользователь включает уведомления.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (response) {
          final target = NotificationTarget.decode(response.payload);
          if (target != null) notifier._taps.add(target);
        },
      );
      final launch = await plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        launchTarget = NotificationTarget.decode(
          launch!.notificationResponse?.payload,
        );
      }
    } on Object catch (e) {
      // Без уведомлений чат продолжает работать.
      debugPrint('Notifications unavailable: ${e.runtimeType}');
    }
    return (notifier, launchTarget);
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  @override
  Stream<NotificationTarget> get taps => _taps.stream;

  @override
  Future<bool> hasPermission() async {
    try {
      if (_android case final android?) {
        return await android.areNotificationsEnabled() ?? false;
      }
      if (_ios case final ios?) {
        return (await ios.checkPermissions())?.isEnabled ?? false;
      }
    } on Object {
      return false;
    }
    return false;
  }

  @override
  Future<bool> requestPermission() async {
    try {
      if (_android case final android?) {
        // До Android 13 разрешения нет: результат null, смотрим текущее состояние.
        return await android.requestNotificationsPermission() ??
            await hasPermission();
      }
      if (_ios case final ios?) {
        return await ios.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            false;
      }
    } on Object {
      return false;
    }
    return false;
  }

  @override
  Future<void> showNewMessages({
    required String user,
    required String channel,
    required int count,
  }) async {
    final l = _strings();
    try {
      await _plugin.show(
        id: notificationId(user, channel),
        title: channelTitle(channel),
        body: l.notificationBody(count),
        payload: NotificationTarget(user: user, channel: channel).encode(),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'messages',
            l.notificationChannelName,
            importance: Importance.high,
            priority: Priority.high,
            category: AndroidNotificationCategory.message,
          ),
          iOS: const DarwinNotificationDetails(threadIdentifier: 'messages'),
        ),
      );
    } on Object catch (e) {
      debugPrint('Notification failed: ${e.runtimeType}');
    }
  }

  @override
  Future<void> cancelChannel(String user, String channel) async {
    try {
      await _plugin.cancel(id: notificationId(user, channel));
    } on Object {
      // Уведомления недоступны — убирать нечего.
    }
  }

  @override
  Future<void> cancelUser(String user) async {
    try {
      final active = await _plugin.getActiveNotifications();
      for (final n in active) {
        final target = NotificationTarget.decode(n.payload);
        if (n.id != null && (target == null || target.user == user)) {
          await _plugin.cancel(id: n.id!, tag: n.tag);
        }
      }
    } on Object {
      // Список доставленных недоступен (старый iOS) — убираем все.
      await _plugin.cancelAll().catchError((Object _) {});
    }
  }

  /// Стабильный между запусками id: у `String.hashCode` такой гарантии нет.
  static int notificationId(String user, String channel) {
    final digest = sha1.convert(utf8.encode('$user\n$channel')).bytes;
    return (digest[0] << 24 | digest[1] << 16 | digest[2] << 8 | digest[3]) &
        0x7fffffff;
  }

  static AppLocalizations _strings() {
    final locale = PlatformDispatcher.instance.locale;
    return lookupAppLocalizations(
      AppLocalizations.delegate.isSupported(locale)
          ? locale
          : const Locale('en'),
    );
  }
}
