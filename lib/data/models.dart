/// Неизменяемые модели данных. Не зависят от Flutter и HTTP-клиента.
library;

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

  /// Сервер хранит время то в секундах, то в миллисекундах.
  static DateTime? _parseTime(Object? raw) {
    if (raw is! int || raw <= 0) return null;
    final millis = raw < 100000000000 ? raw * 1000 : raw;
    return DateTime.fromMillisecondsSinceEpoch(millis);
  }
}

enum OutgoingStatus {
  /// Запрос в пути.
  sending,

  /// Сервер ответил успехом, но идентификатор ещё не известен.
  sent,

  /// Ответа нет или он ошибочный: сообщение могло дойти, а могло и нет.
  uncertain,
}

/// Локальное исходящее сообщение, ещё не связанное с серверным.
class OutgoingMessage {
  const OutgoingMessage({
    required this.localId,
    required this.text,
    required this.status,
    this.sentAfterId,
  });

  final String localId;
  final String text;
  final OutgoingStatus status;

  /// Самый новый известный id на момент отправки: серверная копия будет новее.
  final int? sentAfterId;

  OutgoingMessage copyWith({OutgoingStatus? status, int? sentAfterId}) =>
      OutgoingMessage(
        localId: localId,
        text: text,
        status: status ?? this.status,
        sentAfterId: sentAfterId ?? this.sentAfterId,
      );
}
