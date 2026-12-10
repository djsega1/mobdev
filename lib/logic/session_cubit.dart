import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/account_store.dart';
import '../data/chat_api.dart';
import '../data/draft_store.dart';
import '../data/models.dart';
import '../data/session_storage.dart';
import '../platform/notifier.dart';

sealed class SessionState {
  const SessionState();
}

/// Читаем сохранённую сессию при запуске.
class SessionRestoring extends SessionState {
  const SessionRestoring();
}

class SessionLoggedOut extends SessionState {
  const SessionLoggedOut({this.expired = false});

  /// true — сессию завершил сервер (401), а не пользователь.
  final bool expired;
}

class SessionActive extends SessionState {
  const SessionActive(this.session);
  final Session session;
}

/// Кто вошёл в приложение. Единственное место, где сессия начинается и заканчивается.
class SessionCubit extends Cubit<SessionState> {
  SessionCubit({
    required this._api,
    required this._storage,
    required this._drafts,
    required this._accounts,
    required this._notifier,
  }) : super(const SessionRestoring());

  final ChatApi _api;
  final SessionStorage _storage;
  final DraftStore _drafts;
  final AccountStorage _accounts;
  final Notifier _notifier;

  Future<void> restore() async {
    final saved = await _storage.read();
    if (state is! SessionRestoring) return;
    emit(saved == null ? const SessionLoggedOut() : SessionActive(saved));
  }

  Future<void> loggedIn(Session session) async {
    await _storage.write(session);
    emit(SessionActive(session));
  }

  /// Выход по кнопке: сервер забывает токен, а все локальные данные аккаунта
  /// (кэш, отметки, очередь, черновики) и его уведомления удаляются.
  Future<void> logout() async {
    final current = state;
    if (current is! SessionActive) return;
    emit(const SessionLoggedOut());
    final session = current.session;
    // Ответ не важен: локально сессия уже завершена.
    _api.logout(session.token).ignore();
    await _storage.clear();
    await _accounts.wipe(session.user);
    await _drafts.clearUser(session.user);
    await _notifier.cancelUser(session.user);
  }

  /// Сервер ответил 401. Сразу несколько таких ответов завершат сессию один раз:
  /// второй и следующие уже не совпадут с текущей сессией.
  Future<void> unauthorized(Session session) async {
    final current = state;
    if (current is! SessionActive || current.session != session) return;
    emit(const SessionLoggedOut(expired: true));
    // Кэш, очередь и черновики не удаляем: пользователь не выходил сам. Они
    // не показываются до входа и вернутся после входа в этот же аккаунт.
    await _storage.clear();
  }
}
