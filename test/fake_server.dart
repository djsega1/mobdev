import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:chat_app/data/chat_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Сервер чата в памяти. Ведёт счётчики запросов и умеет имитировать сбои.
class FakeServer {
  FakeServer({Map<String, String>? users}) : users = users ?? {'alice': 'pw'};

  final Map<String, String> users;
  final Map<String, String> tokens = {};
  final Map<String, List<Map<String, Object?>>> channels = {};
  int _nextId = 1;

  /// Сколько раз вызывался каждый путь (`login`, `channels`, `channel`, `messages`...).
  final Map<String, int> calls = {};
  int get totalCalls => calls.values.fold(0, (a, b) => a + b);

  /// Следующий запрос на этот путь упадёт так (одноразово).
  final Map<String, Object> failNext = {};

  /// Ответ на этот путь задерживается, пока не завершится completer.
  final Map<String, Completer<void>> gates = {};

  /// false — сервер отвечает на отправку без id (просто «OK»).
  bool returnIdOnSend = true;

  /// Все защищённые запросы получают 401.
  bool rejectAllTokens = false;

  /// Сети нет: все запросы падают, не дойдя до сервера.
  bool offline = false;

  late final http.Client client = MockClient(_handle);

  ChatApi api() => ChatApi(client, baseUrl: Uri.parse('https://chat.test/'));

  void addChannel(String name, {int messages = 0, String from = 'bob'}) {
    final list = channels.putIfAbsent(name, () => []);
    for (var i = 0; i < messages; i++) {
      list.add(_message(from, name, 'm$_nextId'));
    }
  }

  /// Сообщение «от кого-то ещё», пришедшее на сервер.
  int post(String channel, String from, String text) {
    final message = _message(from, channel, text);
    channels.putIfAbsent(channel, () => []).add(message);
    return message['id']! as int;
  }

  Map<String, Object?> _message(String from, String to, String text) => {
    'id': _nextId++,
    'from': from,
    'to': to,
    'data': {
      'Text': {'text': text},
    },
    'time': 1700000000000,
  };

  List<String> texts(String channel) => [
    for (final m in channels[channel] ?? const [])
      ((m['data']! as Map)['Text'] as Map)['text'] as String,
  ];

  Future<http.Response> _handle(http.Request request) async {
    final segments = request.url.pathSegments;
    final path = segments.first;
    if (offline) throw noNetwork;
    calls[path] = (calls[path] ?? 0) + 1;

    final gate = gates[path];
    if (gate != null) await gate.future;

    final failure = failNext.remove(path);
    if (failure is int) return http.Response('fail', failure);
    if (failure != null) throw failure;

    String? user() {
      if (rejectAllTokens) return null;
      return tokens[request.headers['X-Auth-Token']];
    }

    switch (path) {
      case 'login':
        final body = jsonDecode(request.body) as Map<String, Object?>;
        final name = body['name'];
        if (users[name] == null || users[name] != body['pwd']) {
          return http.Response('Wrong login / password', 401);
        }
        final token = 'token-$name-${tokens.length}';
        tokens[token] = name! as String;
        return http.Response(token, 200);
      case 'logout':
        tokens.remove(request.headers['X-Auth-Token']);
        return http.Response('', 200);
      case 'channels':
        if (rejectAllTokens) return http.Response('No user', 401);
        return _json(channels.keys.toList());
      case 'channel':
        if (rejectAllTokens) return http.Response('No user', 401);
        final name = segments[1];
        final q = request.url.queryParameters;
        final limit = int.parse(q['limit']!);
        final last = int.parse(q['lastKnownId']!);
        final reverse = q['reverse'] == 'true';
        final all = channels[name] ?? const [];
        final page = reverse
            ? all.reversed.where((m) => (m['id']! as int) < last).take(limit)
            : all.where((m) => (m['id']! as int) > last).take(limit);
        return _json(page.toList());
      case 'messages':
        final from = user();
        if (from == null) return http.Response('No user for token', 401);
        final body = jsonDecode(request.body) as Map<String, Object?>;
        final text = ((body['data']! as Map)['Text'] as Map)['text'] as String;
        final id = post(body['to']! as String, from, text);
        return http.Response(returnIdOnSend ? '$id' : 'OK', 200);
      case 'thumb' || 'img':
        // «Картинка»: байты, по которым видно, какую из них отдали.
        return http.Response.bytes(
          utf8.encode('$path:${segments.skip(1).join('/')}'),
          200,
        );
      default:
        return http.Response('not found', 404);
    }
  }

  static http.Response _json(Object value) => http.Response.bytes(
    utf8.encode(jsonEncode(value)),
    200,
    headers: {'content-type': 'application/json'},
  );
}

/// «Нет сети»: соединение не установилось, сервер запрос не получил.
const noNetwork = SocketException('Network is unreachable');

/// Ответ потерялся: запрос ушёл, результат неизвестен.
final lostResponse = TimeoutException('response lost');
