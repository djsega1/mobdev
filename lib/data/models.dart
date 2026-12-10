/// Неизменяемые модели данных. Не зависят от Flutter и HTTP-клиента.
library;

import 'dart:convert';

/// Авторизованная сессия: имя пользователя и токен сервера.
class Session {
  const Session({required this.user, required this.token});

  final String user;
  final String token;

  @override
  bool operator ==(Object other) =>
      other is Session && other.user == user && other.token == token;

  @override
  int get hashCode => Object.hash(user, token);

  /// Токен не печатается, чтобы не попасть в логи.
  @override
  String toString() => 'Session($user)';
}

/// `news@channel` → `news`.
String channelTitle(String channel) {
  const suffix = '@channel';
  if (channel.endsWith(suffix) && channel.length > suffix.length) {
    return channel.substring(0, channel.length - suffix.length);
  }
  return channel;
}

enum ImageKind { thumb, full }

sealed class MessageContent {
  const MessageContent();
}

class TextContent extends MessageContent {
  const TextContent(this.text);
  final String text;
}

class ImageContent extends MessageContent {
  const ImageContent(this.path);

  /// Путь картинки на сервере, например `tool/tmp/pic.png`.
  final String path;
}

/// Сообщение, полученное с сервера (или подтверждённое им).
class Message {
  const Message({
    required this.id,
    required this.from,
    required this.channel,
    required this.content,
    this.time,
  });

  final int id;
  final String from;
  final String channel;
  final MessageContent content;
  final DateTime? time;

  /// Разбирает JSON сервера. Сообщения неизвестного формата пропускаются (null).
  static Message? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final id = json['id'];
    final from = json['from'];
    final to = json['to'];
    final data = json['data'];
    if (id is! int || from is! String || data is! Map<String, Object?>) {
      return null;
    }

    final MessageContent content;
    final text = data['Text'];
    final image = data['Image'];
    if (text is Map<String, Object?> && text['text'] is String) {
      content = TextContent(text['text'] as String);
    } else if (image is Map<String, Object?> && image['link'] is String) {
      content = ImageContent(image['link'] as String);
    } else {
      return null;
    }

    return Message(
      id: id,
      from: from,
      channel: to is String ? to : '',
      content: content,
      time: _parseTime(json['time']),
    );
  }

  /// Формат сервера: кэш читается тем же [fromJson].
  Map<String, Object?> toJson() => {
    'id': id,
    'from': from,
    'to': channel,
    'data': switch (content) {
      TextContent(:final text) => {
        'Text': {'text': text},
      },
      ImageContent(:final path) => {
        'Image': {'link': path},
      },
    },
    if (time != null) 'time': time!.millisecondsSinceEpoch,
  };

  /// Сервер хранит время то в секундах, то в миллисекундах.
  static DateTime? _parseTime(Object? raw) {
    if (raw is! int || raw <= 0) return null;
    final millis = raw < 100000000000 ? raw * 1000 : raw;
    return DateTime.fromMillisecondsSinceEpoch(millis);
  }
}

enum QueueStatus {
  /// Ждёт своей очереди или сети. Можно изменить или отменить.
  queued,

  /// Запрос начат. Статус сохраняется на диск до запроса.
  sending,

  /// Ответ потерялся или приложение закрылось во время запроса:
  /// сообщение могло дойти, а могло и нет. Очередь канала ждёт решения.
  uncertain,

  /// Сервер отказал (4xx): сообщение точно не сохранено.
  failed,
}

/// Исходящее сообщение в очереди аккаунта.
class QueuedMessage {
  const QueuedMessage({
    required this.localId,
    required this.channel,
    required this.text,
    required this.status,
  });

  final String localId;
  final String channel;
  final String text;
  final QueueStatus status;

  /// Начата ли отправка: тогда менять и отменять уже нельзя.
  bool get started => status == QueueStatus.sending;

  QueuedMessage copyWith({String? text, QueueStatus? status}) => QueuedMessage(
    localId: localId,
    channel: channel,
    text: text ?? this.text,
    status: status ?? this.status,
  );

  Map<String, Object?> toJson() => {
    'id': localId,
    'channel': channel,
    'text': text,
    'status': status.name,
  };

  static QueuedMessage? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final id = json['id'];
    final channel = json['channel'];
    final text = json['text'];
    if (id is! String || channel is! String || text is! String) return null;
    final status = QueueStatus.values
        .where((s) => s.name == json['status'])
        .firstOrNull;
    return QueuedMessage(
      localId: id,
      channel: channel,
      text: text,
      status: status ?? QueueStatus.uncertain,
    );
  }
}

/// Куда ведёт уведомление: канал конкретного аккаунта.
class NotificationTarget {
  const NotificationTarget({required this.user, required this.channel});

  final String user;
  final String channel;

  String encode() => jsonEncode({'user': user, 'channel': channel});

  static NotificationTarget? decode(String? payload) {
    if (payload == null) return null;
    try {
      final json = jsonDecode(payload);
      if (json is Map && json['user'] is String && json['channel'] is String) {
        return NotificationTarget(
          user: json['user'] as String,
          channel: json['channel'] as String,
        );
      }
    } on FormatException {
      // Чужой или повреждённый payload — просто игнорируем.
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is NotificationTarget &&
      other.user == user &&
      other.channel == channel;

  @override
  int get hashCode => Object.hash(user, channel);
}
