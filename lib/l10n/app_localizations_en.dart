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
      'Saved messages, drafts, the send queue and notifications of this account on this device will be deleted.';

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

  @override
  String get staleChannels => 'Showing the saved channel list';

  @override
  String get staleMessages => 'Showing saved messages';

  @override
  String get updating => 'Updating…';

  @override
  String get chatNotLoaded => 'This chat has not been loaded yet';

  @override
  String get chatNotLoadedHint => 'Connect to the internet to load messages.';

  @override
  String get imageNeedsInternet =>
      'This image is not saved on the device. Loading it requires an internet connection.';

  @override
  String get thumbUnavailable => 'Preview is unavailable offline';

  @override
  String get newMessages => 'New messages';

  @override
  String get notificationsEnable => 'Turn on notifications';

  @override
  String get notificationsDisable => 'Turn off notifications';

  @override
  String get notificationsBlocked =>
      'Notifications are blocked in system settings';

  @override
  String get notificationsOn => 'Notifications are on';

  @override
  String get notificationsOff => 'Notifications are off';

  @override
  String get notificationsDenied =>
      'Notification permission was not granted. Unread counters keep working.';

  @override
  String get muteChannel => 'Mute channel';

  @override
  String get unmuteChannel => 'Unmute channel';

  @override
  String get channelMuted => 'Channel notifications are off';

  @override
  String get channelUnmuted => 'Channel notifications are on';

  @override
  String unreadCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unread',
      one: '$count unread',
    );
    return '$_temp0';
  }

  @override
  String notificationBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new messages',
      one: '$count new message',
    );
    return '$_temp0';
  }

  @override
  String get notificationChannelName => 'New messages';

  @override
  String get statusQueued => 'Queued';

  @override
  String get statusFailed => 'The server rejected the message';

  @override
  String get uncertainHint =>
      'The server may have received it already. Check the conversation before retrying.';

  @override
  String get queueWaits =>
      'Later messages in this channel wait until you decide what to do with this one.';

  @override
  String get editQueued => 'Edit';

  @override
  String get cancelQueued => 'Cancel';

  @override
  String get removeFromQueue => 'Remove';

  @override
  String get editTitle => 'Edit message';

  @override
  String get save => 'Save';

  @override
  String get editTooLate =>
      'Sending has already started, the message can no longer be edited';

  @override
  String get removeTitle => 'Remove from queue?';

  @override
  String get removeBody =>
      'The message disappears from this device only. If the server has already received it, it stays in the conversation.';

  @override
  String loginToOpen(String user, String channel) {
    return 'Sign in as $user to open channel $channel';
  }
}
