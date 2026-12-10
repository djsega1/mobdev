import 'dart:typed_data';

import 'api_exceptions.dart';
import 'chat_api.dart';
import 'models.dart';

/// Доступ к серверу в рамках одной сессии.
///
/// - подставляет токен сессии;
/// - на 401 вызывает [onUnauthorized] (сессия завершается);
/// - после [close] (выход или 401) результаты незавершённых запросов не
///   возвращаются: вместо них летит [SessionClosedException].
class ChatRepository {
  ChatRepository({
    required this._api,
    required this.session,
    required this._onUnauthorized,
  });

  final ChatApi _api;
  final Session session;
  final void Function(Session session) _onUnauthorized;
  bool _closed = false;

  String get user => session.user;

  bool get isClosed => _closed;

  void close() => _closed = true;

  Future<List<String>> channels() => _guard(() => _api.channels(session.token));

  Future<List<Message>> messages(
    String channel, {
    required int lastKnownId,
    required bool reverse,
  }) => _guard(
    () => _api.messages(
      session.token,
      channel: channel,
      lastKnownId: lastKnownId,
      reverse: reverse,
    ),
  );

  Future<int?> sendText(String channel, String text) => _guard(
    () => _api.sendText(
      session.token,
      from: session.user,
      channel: channel,
      text: text,
    ),
  );

  Future<Uint8List> image(ImageKind kind, String path) =>
      _guard(() => _api.image(session.token, kind, path));

  Future<T> _guard<T>(Future<T> Function() call) async {
    if (_closed) throw const SessionClosedException();
    try {
      final result = await call();
      if (_closed) throw const SessionClosedException();
      return result;
    } on UnauthorizedException {
      if (_closed) throw const SessionClosedException();
      _onUnauthorized(session);
      rethrow;
    } on ApiException {
      if (_closed) throw const SessionClosedException();
      rethrow;
    }
  }
}
