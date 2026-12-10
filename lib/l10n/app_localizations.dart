import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ru.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ru'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Channels'**
  String get appTitle;

  /// No description provided for @loginTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get loginTitle;

  /// No description provided for @loginField.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get loginField;

  /// No description provided for @passwordField.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get passwordField;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @loginButton.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get loginButton;

  /// No description provided for @errorEmptyFields.
  ///
  /// In en, this message translates to:
  /// **'Enter login and password'**
  String get errorEmptyFields;

  /// No description provided for @errorInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Invalid login or password'**
  String get errorInvalidCredentials;

  /// No description provided for @errorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the server'**
  String get errorNetwork;

  /// No description provided for @errorServer.
  ///
  /// In en, this message translates to:
  /// **'Service temporarily unavailable'**
  String get errorServer;

  /// No description provided for @sessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Session expired. Please sign in again'**
  String get sessionExpired;

  /// No description provided for @channelsTitle.
  ///
  /// In en, this message translates to:
  /// **'Channels'**
  String get channelsTitle;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get logout;

  /// No description provided for @logoutTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get logoutTitle;

  /// No description provided for @logoutBody.
  ///
  /// In en, this message translates to:
  /// **'Saved messages, drafts, the send queue and notifications of this account on this device will be deleted.'**
  String get logoutBody;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @channelsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No channels yet'**
  String get channelsEmpty;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @selectChat.
  ///
  /// In en, this message translates to:
  /// **'Select a chat'**
  String get selectChat;

  /// No description provided for @closeChat.
  ///
  /// In en, this message translates to:
  /// **'Close chat'**
  String get closeChat;

  /// No description provided for @messagesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No messages yet'**
  String get messagesEmpty;

  /// No description provided for @loadOlder.
  ///
  /// In en, this message translates to:
  /// **'Load earlier messages'**
  String get loadOlder;

  /// No description provided for @loadOlderFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load earlier messages'**
  String get loadOlderFailed;

  /// No description provided for @historyStart.
  ///
  /// In en, this message translates to:
  /// **'Beginning of the conversation'**
  String get historyStart;

  /// No description provided for @messageHint.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get messageHint;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @statusSending.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get statusSending;

  /// No description provided for @statusSent.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get statusSent;

  /// No description provided for @statusUncertain.
  ///
  /// In en, this message translates to:
  /// **'Could not confirm sending'**
  String get statusUncertain;

  /// No description provided for @retrySend.
  ///
  /// In en, this message translates to:
  /// **'Send again'**
  String get retrySend;

  /// No description provided for @returnToEditor.
  ///
  /// In en, this message translates to:
  /// **'Back to editor'**
  String get returnToEditor;

  /// No description provided for @retryDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Send again?'**
  String get retryDialogTitle;

  /// No description provided for @retryDialogBody.
  ///
  /// In en, this message translates to:
  /// **'The server may have received this message already. Sending it again may create a duplicate.'**
  String get retryDialogBody;

  /// No description provided for @retryDialogConfirm.
  ///
  /// In en, this message translates to:
  /// **'Send anyway'**
  String get retryDialogConfirm;

  /// No description provided for @imageFrom.
  ///
  /// In en, this message translates to:
  /// **'Image from {sender}'**
  String imageFrom(String sender);

  /// No description provided for @openImageHint.
  ///
  /// In en, this message translates to:
  /// **'Open full screen'**
  String get openImageHint;

  /// No description provided for @imageLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the image'**
  String get imageLoadFailed;

  /// No description provided for @closeImage.
  ///
  /// In en, this message translates to:
  /// **'Close image'**
  String get closeImage;

  /// No description provided for @staleChannels.
  ///
  /// In en, this message translates to:
  /// **'Showing the saved channel list'**
  String get staleChannels;

  /// No description provided for @staleMessages.
  ///
  /// In en, this message translates to:
  /// **'Showing saved messages'**
  String get staleMessages;

  /// No description provided for @updating.
  ///
  /// In en, this message translates to:
  /// **'Updating…'**
  String get updating;

  /// No description provided for @chatNotLoaded.
  ///
  /// In en, this message translates to:
  /// **'This chat has not been loaded yet'**
  String get chatNotLoaded;

  /// No description provided for @chatNotLoadedHint.
  ///
  /// In en, this message translates to:
  /// **'Connect to the internet to load messages.'**
  String get chatNotLoadedHint;

  /// No description provided for @imageNeedsInternet.
  ///
  /// In en, this message translates to:
  /// **'This image is not saved on the device. Loading it requires an internet connection.'**
  String get imageNeedsInternet;

  /// No description provided for @thumbUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Preview is unavailable offline'**
  String get thumbUnavailable;

  /// No description provided for @newMessages.
  ///
  /// In en, this message translates to:
  /// **'New messages'**
  String get newMessages;

  /// No description provided for @notificationsEnable.
  ///
  /// In en, this message translates to:
  /// **'Turn on notifications'**
  String get notificationsEnable;

  /// No description provided for @notificationsDisable.
  ///
  /// In en, this message translates to:
  /// **'Turn off notifications'**
  String get notificationsDisable;

  /// No description provided for @notificationsBlocked.
  ///
  /// In en, this message translates to:
  /// **'Notifications are blocked in system settings'**
  String get notificationsBlocked;

  /// No description provided for @notificationsOn.
  ///
  /// In en, this message translates to:
  /// **'Notifications are on'**
  String get notificationsOn;

  /// No description provided for @notificationsOff.
  ///
  /// In en, this message translates to:
  /// **'Notifications are off'**
  String get notificationsOff;

  /// No description provided for @notificationsDenied.
  ///
  /// In en, this message translates to:
  /// **'Notification permission was not granted. Unread counters keep working.'**
  String get notificationsDenied;

  /// No description provided for @muteChannel.
  ///
  /// In en, this message translates to:
  /// **'Mute channel'**
  String get muteChannel;

  /// No description provided for @unmuteChannel.
  ///
  /// In en, this message translates to:
  /// **'Unmute channel'**
  String get unmuteChannel;

  /// No description provided for @channelMuted.
  ///
  /// In en, this message translates to:
  /// **'Channel notifications are off'**
  String get channelMuted;

  /// No description provided for @channelUnmuted.
  ///
  /// In en, this message translates to:
  /// **'Channel notifications are on'**
  String get channelUnmuted;

  /// No description provided for @unreadCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} unread} other{{count} unread}}'**
  String unreadCount(int count);

  /// No description provided for @notificationBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} new message} other{{count} new messages}}'**
  String notificationBody(int count);

  /// No description provided for @notificationChannelName.
  ///
  /// In en, this message translates to:
  /// **'New messages'**
  String get notificationChannelName;

  /// No description provided for @statusQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get statusQueued;

  /// No description provided for @statusFailed.
  ///
  /// In en, this message translates to:
  /// **'The server rejected the message'**
  String get statusFailed;

  /// No description provided for @uncertainHint.
  ///
  /// In en, this message translates to:
  /// **'The server may have received it already. Check the conversation before retrying.'**
  String get uncertainHint;

  /// No description provided for @queueWaits.
  ///
  /// In en, this message translates to:
  /// **'Later messages in this channel wait until you decide what to do with this one.'**
  String get queueWaits;

  /// No description provided for @editQueued.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get editQueued;

  /// No description provided for @cancelQueued.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancelQueued;

  /// No description provided for @removeFromQueue.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeFromQueue;

  /// No description provided for @editTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit message'**
  String get editTitle;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @editTooLate.
  ///
  /// In en, this message translates to:
  /// **'Sending has already started, the message can no longer be edited'**
  String get editTooLate;

  /// No description provided for @removeTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove from queue?'**
  String get removeTitle;

  /// No description provided for @removeBody.
  ///
  /// In en, this message translates to:
  /// **'The message disappears from this device only. If the server has already received it, it stays in the conversation.'**
  String get removeBody;

  /// No description provided for @loginToOpen.
  ///
  /// In en, this message translates to:
  /// **'Sign in as {user} to open channel {channel}'**
  String loginToOpen(String user, String channel);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ru'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ru':
      return AppLocalizationsRu();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
