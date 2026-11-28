import 'package:material_ui/material_ui.dart';

import 'data/contacts_repository.dart';
import 'l10n/app_localizations.dart';
import 'ui/contacts_screen.dart';

void main() {
  runApp(const ContactsApp(repository: DeviceContactsRepository()));
}

class ContactsApp extends StatelessWidget {
  const ContactsApp({super.key, required this.repository});

  final ContactsRepository repository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      theme: ThemeData(colorSchemeSeed: Colors.indigo),
      // Свои строки + переводы стандартных виджетов (Material, Cupertino, Widgets).
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: ContactsScreen(repository: repository),
    );
  }
}
