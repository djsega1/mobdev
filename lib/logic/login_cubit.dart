import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/api_exceptions.dart';
import '../data/chat_api.dart';
import '../data/models.dart';

enum LoginError { emptyFields, invalidCredentials, network, server }

class LoginState {
  const LoginState({this.submitting = false, this.error});

  final bool submitting;
  final LoginError? error;
}

class LoginCubit extends Cubit<LoginState> {
  LoginCubit({required this._api, required this._onSuccess})
    : super(const LoginState());

  final ChatApi _api;
  final Future<void> Function(Session session) _onSuccess;

  Future<void> submit(String login, String password) async {
    // Повторное нажатие во время запроса не отправляет ещё один.
    if (state.submitting) return;
    final name = login.trim();
    if (name.isEmpty || password.isEmpty) {
      emit(const LoginState(error: LoginError.emptyFields));
      return;
    }

    emit(const LoginState(submitting: true));
    try {
      final token = await _api.login(name, password);
      await _onSuccess(Session(user: name, token: token));
    } on UnauthorizedException {
      _fail(LoginError.invalidCredentials);
    } on NetworkException {
      _fail(LoginError.network);
    } on ApiException {
      _fail(LoginError.server);
    }
  }

  void _fail(LoginError error) {
    if (!isClosed) emit(LoginState(error: error));
  }
}
