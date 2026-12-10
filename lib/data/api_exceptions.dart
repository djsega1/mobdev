/// Ошибки сетевого слоя. Интерфейс различает их и показывает разные тексты.
sealed class ApiException implements Exception {
  const ApiException();
}

/// Не удалось связаться с сервером: нет сети, DNS, таймаут, обрыв соединения.
class NetworkException extends ApiException {
  const NetworkException(this.cause);
  final Object cause;

  @override
  String toString() => 'NetworkException(${cause.runtimeType})';
}

/// 401: неверный логин/пароль при входе или недействительный токен.
class UnauthorizedException extends ApiException {
  const UnauthorizedException();

  @override
  String toString() => 'UnauthorizedException';
}

/// Сервер ответил ошибкой (5xx, неожиданный 4xx) или непонятным телом.
class ServerException extends ApiException {
  const ServerException(this.statusCode);

  /// null — ответ пришёл, но его не удалось разобрать.
  final int? statusCode;

  @override
  String toString() => 'ServerException($statusCode)';
}

/// Сессия завершилась, пока запрос был в пути. Результат нужно просто забыть.
class SessionClosedException extends ApiException {
  const SessionClosedException();

  @override
  String toString() => 'SessionClosedException';
}
