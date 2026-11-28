import 'package:material_ui/material_ui.dart';

import '../data/contact_item.dart';
import '../l10n/app_localizations.dart';

/// Детали контакта. Данные уже загружены вместе со списком, к адресной книге не обращается.
class ContactDetailsScreen extends StatelessWidget {
  const ContactDetailsScreen({super.key, required this.contact});

  final ContactItem contact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final name = contact.name.isEmpty ? l10n.noName : contact.name;
    // Пустые разделы не показываем.
    final sections = [
      (l10n.phones, Icons.phone, contact.phones.isEmpty ? [l10n.noPhone] : contact.phones),
      (l10n.emails, Icons.email_outlined, contact.emails),
      (l10n.organization, Icons.business, contact.organizations),
      (l10n.addresses, Icons.place_outlined, contact.addresses),
      (l10n.websites, Icons.link, contact.websites),
      (l10n.dates, Icons.event, contact.dates),
      (l10n.notes, Icons.notes, contact.notes),
    ].where((s) => s.$3.isNotEmpty);

    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: SafeArea(
        top: false,
        child: ListView(
          children: [
            for (final (title, icon, values) in sections) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Text(title, style: Theme.of(context).textTheme.titleSmall),
              ),
              for (final value in values)
                ListTile(leading: Icon(icon), title: SelectableText(value)),
            ],
          ],
        ),
      ),
    );
  }
}
