import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../data/chat_api.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../logic/login_cubit.dart';
import '../logic/session_cubit.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key, this.expired = false, this.target});

  /// Показать, что сессию завершил сервер.
  final bool expired;

  /// Нажатое уведомление: канал откроется после входа в этот аккаунт.
  final NotificationTarget? target;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => LoginCubit(
        api: context.read<ChatApi>(),
        onSuccess: context.read<SessionCubit>().loggedIn,
      ),
      child: _LoginView(expired: expired, target: target),
    );
  }
}

class _LoginView extends StatefulWidget {
  const _LoginView({required this.expired, required this.target});

  final bool expired;
  final NotificationTarget? target;

  @override
  State<_LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<_LoginView> {
  late final _login = TextEditingController(text: widget.target?.user);
  final _password = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _login.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    TextInput.finishAutofillContext();
    context.read<LoginCubit>().submit(_login.text, _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final state = context.watch<LoginCubit>().state;

    return Scaffold(
      appBar: AppBar(title: Text(l.loginTitle)),
      body: SafeArea(
        top: false,
        // Прокрутка: форма доступна при открытой клавиатуре и крупном шрифте.
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.expired) ...[
                      Card(
                        color: theme.colorScheme.secondaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(l.sessionExpired),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (widget.target case final target?) ...[
                      Card(
                        color: theme.colorScheme.tertiaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            l.loginToOpen(
                              target.user,
                              channelTitle(target.channel),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    TextField(
                      controller: _login,
                      enabled: !state.submitting,
                      autocorrect: false,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.username],
                      decoration: InputDecoration(
                        labelText: l.loginField,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _password,
                      enabled: !state.submitting,
                      obscureText: _obscure,
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      onSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: l.passwordField,
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          tooltip: _obscure ? l.showPassword : l.hidePassword,
                          icon: Icon(
                            _obscure ? Icons.visibility : Icons.visibility_off,
                          ),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                    ),
                    if (state.error != null) ...[
                      const SizedBox(height: 16),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _errorText(l, state.error!),
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      // Пока идёт запрос, кнопка неактивна: второй запрос не уйдёт.
                      onPressed: state.submitting ? null : _submit,
                      child: state.submitting
                          ? Semantics(
                              label: l.loginButton,
                              child: const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : Text(l.loginButton),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _errorText(AppLocalizations l, LoginError error) =>
      switch (error) {
        LoginError.emptyFields => l.errorEmptyFields,
        LoginError.invalidCredentials => l.errorInvalidCredentials,
        LoginError.network => l.errorNetwork,
        LoginError.server => l.errorServer,
      };
}
