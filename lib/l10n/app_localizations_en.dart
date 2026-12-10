// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Channels';

  @override
  String get loginTitle => 'Sign in';

  @override
  String get loginField => 'Login';

  @override
  String get passwordField => 'Password';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get loginButton => 'Sign in';

  @override
  String get errorEmptyFields => 'Enter login and password';

  @override
  String get errorInvalidCredentials => 'Invalid login or password';

  @override
  String get errorNetwork => 'Could not reach the server';

  @override
  String get errorServer => 'Service temporarily unavailable';

  @override
  String get sessionExpired => 'Session expired. Please sign in again';

  @override
  String get channelsTitle => 'Channels';

  @override
  String get logout => 'Sign out';

  @override
  String get logoutTitle => 'Sign out?';

  @override
  String get logoutBody =>
      'Drafts and unsent messages on this device will be deleted.';

  @override
  String get cancel => 'Cancel';

  @override
  String get channelsEmpty => 'No channels yet';

  @override
  String get retry => 'Retry';

  @override
  String get refresh => 'Refresh';

  @override
  String get selectChat => 'Select a chat';

  @override
  String get closeChat => 'Close chat';

  @override
  String get messagesEmpty => 'No messages yet';

  @override
  String get loadOlder => 'Load earlier messages';

  @override
  String get loadOlderFailed => 'Could not load earlier messages';

  @override
  String get historyStart => 'Beginning of the conversation';

  @override
  String get messageHint => 'Message';

  @override
  String get send => 'Send';

  @override
  String get statusSending => 'Sending…';

  @override
  String get statusSent => 'Sent';

  @override
  String get statusUncertain => 'Could not confirm sending';

  @override
  String get retrySend => 'Send again';

  @override
  String get returnToEditor => 'Back to editor';

  @override
  String get retryDialogTitle => 'Send again?';

  @override
  String get retryDialogBody =>
      'The server may have received this message already. Sending it again may create a duplicate.';

  @override
  String get retryDialogConfirm => 'Send anyway';

  @override
  String imageFrom(String sender) {
    return 'Image from $sender';
  }

  @override
  String get openImageHint => 'Open full screen';

  @override
  String get imageLoadFailed => 'Could not load the image';

  @override
  String get closeImage => 'Close image';
}
