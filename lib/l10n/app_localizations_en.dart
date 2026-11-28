// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Contacts';

  @override
  String get loading => 'Loading contacts…';

  @override
  String get searchHint => 'Search by name';

  @override
  String get clearSearch => 'Clear search';

  @override
  String foundCount(int count) {
    return 'Found: $count';
  }

  @override
  String get sortAscending => 'A–Z';

  @override
  String get sortDescending => 'Z–A';

  @override
  String get sortTooltip => 'Change sort order';

  @override
  String get noName => 'No name';

  @override
  String get noPhone => 'No phone number';

  @override
  String get hasEmail => 'Has email';

  @override
  String get emptyAddressBook => 'Your address book is empty';

  @override
  String get emptySearch => 'No contacts match your search';

  @override
  String get accessDenied =>
      'No access to contacts. Allow access to see your address book.';

  @override
  String get accessPermanentlyDenied =>
      'Access to contacts is denied. The system will not ask again, so allow access in the app settings.';

  @override
  String get requestAccess => 'Request access';

  @override
  String get openSettings => 'Open settings';

  @override
  String get loadError => 'Could not read contacts';

  @override
  String get retry => 'Try again';

  @override
  String get phones => 'Phone numbers';

  @override
  String get emails => 'Email';

  @override
  String get organization => 'Organization';

  @override
  String get addresses => 'Addresses';

  @override
  String get websites => 'Websites';

  @override
  String get dates => 'Dates';

  @override
  String get notes => 'Notes';
}
