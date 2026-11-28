import 'package:material_ui/material_ui.dart';

import '../data/contact_item.dart';
import '../data/contacts_repository.dart';
import '../l10n/app_localizations.dart';
import '../logic/contacts_controller.dart';
import 'contact_details_screen.dart';

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key, required this.repository});

  final ContactsRepository repository;

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  // State не пересоздаётся при перерисовке, повороте экрана и возврате с экрана деталей,
  // поэтому контроллер (и загруженные контакты) создаётся один раз.
  late final ContactsController _controller;
  late final AppLifecycleListener _lifecycle;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller = ContactsController(widget.repository)..start();
    // Возврат в приложение (например, из настроек) — перепроверяем доступ.
    _lifecycle = AppLifecycleListener(onResume: _controller.onResume);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _controller.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final loaded =
            _controller.status == ContactsStatus.loaded && _controller.totalCount > 0;
        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.appTitle),
            actions: [
              if (loaded)
                TextButton.icon(
                  onPressed: _controller.toggleSort,
                  icon: Icon(
                    _controller.ascending ? Icons.arrow_downward : Icons.arrow_upward,
                  ),
                  label: Text(
                    _controller.ascending ? l10n.sortAscending : l10n.sortDescending,
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
            ],
          ),
          // AppBar сам учитывает верхнюю область, SafeArea — вырез и панели по бокам и снизу.
          body: SafeArea(top: false, child: _buildBody(l10n)),
        );
      },
    );
  }

  Widget _buildBody(AppLocalizations l10n) {
    switch (_controller.status) {
      case ContactsStatus.loading:
        return _Message(text: l10n.loading, child: const CircularProgressIndicator());
      case ContactsStatus.denied:
        return _Message(
          icon: Icons.lock_outline,
          text: l10n.accessDenied,
          child: FilledButton(
            onPressed: _controller.requestAccess,
            child: Text(l10n.requestAccess),
          ),
        );
      case ContactsStatus.permanentlyDenied:
        return _Message(
          icon: Icons.lock_outline,
          text: l10n.accessPermanentlyDenied,
          child: FilledButton.icon(
            onPressed: _controller.requestAccess,
            icon: const Icon(Icons.settings),
            label: Text(l10n.openSettings),
          ),
        );
      case ContactsStatus.error:
        return _Message(
          icon: Icons.error_outline,
          text: l10n.loadError,
          child: FilledButton(
            onPressed: _controller.requestAccess,
            child: Text(l10n.retry),
          ),
        );
      case ContactsStatus.loaded:
        if (_controller.totalCount == 0) {
          return _Message(icon: Icons.contacts_outlined, text: l10n.emptyAddressBook);
        }
        return _buildList(l10n);
    }
  }

  Widget _buildList(AppLocalizations l10n) {
    final contacts = _controller.contacts;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: TextField(
            controller: _searchController,
            onChanged: _controller.setQuery,
            decoration: InputDecoration(
              hintText: l10n.searchHint,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _controller.query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: l10n.clearSearch,
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        _controller.setQuery('');
                      },
                    ),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              l10n.foundCount(contacts.length),
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        ),
        Expanded(
          child: contacts.isEmpty
              ? _Message(icon: Icons.search_off, text: l10n.emptySearch)
              // Ленивый список: строятся только видимые строки.
              : ListView.builder(
                  itemCount: contacts.length,
                  itemBuilder: (context, index) => _ContactTile(contact: contacts[index]),
                ),
        ),
      ],
    );
  }
}

class _ContactTile extends StatelessWidget {
  const _ContactTile({required this.contact});

  final ContactItem contact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final name = contact.name.isEmpty ? l10n.noName : contact.name;
    return ListTile(
      leading: CircleAvatar(child: Text(name.characters.first.toUpperCase())),
      title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(contact.primaryPhone ?? l10n.noPhone),
      trailing: contact.hasEmail
          ? Icon(Icons.email_outlined, semanticLabel: l10n.hasEmail)
          : null,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => ContactDetailsScreen(contact: contact)),
      ),
    );
  }
}

/// Центрированное сообщение для состояний загрузки, пустого списка, ошибки и т.п.
class _Message extends StatelessWidget {
  const _Message({required this.text, this.icon, this.child});

  final String text;
  final IconData? icon;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    // Прокрутка — чтобы в альбомной ориентации на маленьком экране ничего не обрезалось.
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) Icon(icon, size: 48),
            if (icon != null) const SizedBox(height: 16),
            Text(text, textAlign: TextAlign.center),
            if (child != null) const SizedBox(height: 16),
            ?child,
          ],
        ),
      ),
    );
  }
}
