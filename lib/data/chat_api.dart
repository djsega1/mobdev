import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'api_exceptions.dart';
import 'models.dart';

/// HTTP-клиент сервера чата. Ничего не хранит: токен передаётся в каждый вызов.
///
/// Все ошибки превращаются в [ApiException]. Тела запросов и токены не логируются.
class ChatApi {
  ChatApi(
    this._client, {
    Uri? baseUrl,
    this.timeout = const Duration(seconds: 20),
  }) : baseUrl = baseUrl ?? Uri.parse('https://faerytea.name/');

  final http.Client _client;
  final Uri baseUrl;
  final Duration timeout;

  /// Сервер отдаёт не больше этого числа сообщений за запрос (требование ЛР).
  static const pageSize = 20;

  /// lastKnownId для первой страницы: больше любого реального id.
  static const newestId = 9999999999999;

  static const _authHeader = 'X-Auth-Token';

  Future<String> login(String name, String password) async {
    final response = await _send(
      () => _client.post(
        _url(['login']),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'name': name, 'pwd': password}),
      ),
    );
    final token = response.body.trim();
    if (token.isEmpty) throw const ServerException(null);
    return token;
  }

  Future<void> logout(String token) async {
    await _send(() => _client.post(_url(['logout']), headers: _auth(token)));
  }

  Future<List<String>> channels(String token) async {
    final response = await _send(
      () => _client.get(_url(['channels']), headers: _auth(token)),
    );
    final json = _decode(response);
    if (json is! List) throw const ServerException(null);
    // Сервер может вернуть один канал дважды — убираем повторы, порядок сохраняется.
    return json.whereType<String>().toSet().toList(growable: false);
  }

  /// Страница сообщений канала.
  ///
  /// `reverse: true` — сообщения старше [lastKnownId] (от новых к старым),
  /// `reverse: false` — новее [lastKnownId]. Сам [lastKnownId] не включается.
  Future<List<Message>> messages(
    String token, {
    required String channel,
    required int lastKnownId,
    required bool reverse,
    int limit = pageSize,
  }) async {
    final url = _url(['channel', channel]).replace(
      queryParameters: {
        'limit': '$limit',
        'lastKnownId': '$lastKnownId',
        'reverse': '$reverse',
      },
    );
    final response = await _send(() => _client.get(url, headers: _auth(token)));
    final json = _decode(response);
    if (json is! List) throw const ServerException(null);
    return json.map(Message.fromJson).nonNulls.toList(growable: false);
  }

  /// Отправляет текст. Возвращает id сообщения, если сервер его сообщил.
  ///
  /// API не идемпотентно: при [NetworkException] или [ServerException]
  /// сообщение могло быть сохранено, повторять автоматически нельзя.
  Future<int?> sendText(
    String token, {
    required String from,
    required String channel,
    required String text,
  }) async {
    final response = await _send(
      () => _client.post(
        _url(['messages']),
        headers: {..._auth(token), 'Content-Type': 'application/json'},
        body: jsonEncode({
          'from': from,
          'to': channel,
          'data': {
            'Text': {'text': text},
          },
        }),
      ),
    );
    final body = response.body.trim();
    final plain = int.tryParse(body);
    if (plain != null) return plain;
    try {
      final json = jsonDecode(body);
      if (json is Map && json['id'] is int) return json['id'] as int;
    } on FormatException {
      // Тело без id — сообщение свяжется с серверным при обновлении истории.
    }
    return null;
  }

  Uri thumbUrl(String path) => _url(['thumb', ..._segments(path)]);

  Uri imageUrl(String path) => _url(['img', ..._segments(path)]);

  /// Байты превью или полной картинки. Их сохраняет кэш картинок.
  Future<Uint8List> image(String token, ImageKind kind, String path) async {
    final url = kind == ImageKind.thumb ? thumbUrl(path) : imageUrl(path);
    final response = await _send(() => _client.get(url, headers: _auth(token)));
    if (response.bodyBytes.isEmpty) throw const ServerException(null);
    return response.bodyBytes;
  }

  Map<String, String> _auth(String token) => {_authHeader: token};

  Uri _url(List<String> segments) =>
      baseUrl.replace(pathSegments: [..._segments(baseUrl.path), ...segments]);

  static List<String> _segments(String path) =>
      path.split('/').where((s) => s.isNotEmpty).toList();

  Future<http.Response> _send(Future<http.Response> Function() request) async {
    final http.Response response;
    try {
      response = await request().timeout(timeout);
    } on TimeoutException catch (e) {
      throw NetworkException(e);
    } on SocketException catch (e) {
      // package:http оборачивает SocketException в ClientException, который
      // тоже реализует SocketException, поэтому эта ветка идёт первой.
      throw NetworkException(e, requestSent: !_failedBeforeSending(e));
    } on HandshakeException catch (e) {
      throw NetworkException(e, requestSent: false);
    } on http.ClientException catch (e) {
      throw NetworkException(e);
    }

    final code = response.statusCode;
    if (code == HttpStatus.unauthorized) throw const UnauthorizedException();
    if (code < 200 || code >= 300) throw ServerException(code);
    return response;
  }

  /// Ошибки, после которых запрос точно не ушёл: соединение не установлено.
  static bool _failedBeforeSending(SocketException e) {
    final text = '${e.message} ${e.osError?.message ?? ''}'.toLowerCase();
    const markers = [
      'failed host lookup',
      'no address associated',
      'connection refused',
      'network is unreachable',
      'no route to host',
      'connection failed',
    ];
    return markers.any(text.contains);
  }

  static Object? _decode(http.Response response) {
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw ServerException(response.statusCode);
    }
  }
}
