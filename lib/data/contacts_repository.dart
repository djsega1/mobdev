import 'package:flutter_contacts/flutter_contacts.dart';

import 'contact_item.dart';

enum AccessStatus {
  granted,

  /// Отказано, но системный запрос можно показать ещё раз.
  denied,

  /// Системный запрос больше не покажется, остаются только настройки.
  permanentlyDenied,
}

/// Доступ к адресной книге. В тестах подменяется фейком.
abstract interface class ContactsRepository {
  /// Текущий статус без системного диалога.
  Future<AccessStatus> checkAccess();

  /// Показывает системный запрос, если это ещё возможно.
  Future<AccessStatus> requestAccess();

  Future<void> openSettings();

  Future<List<ContactItem>> loadContacts();
}

class DeviceContactsRepository implements ContactsRepository {
  const DeviceContactsRepository();

  @override
  Future<AccessStatus> checkAccess() async =>
      _map(await FlutterContacts.permissions.check(PermissionType.read));

  @override
  Future<AccessStatus> requestAccess() async =>
      _map(await FlutterContacts.permissions.request(PermissionType.read));

  @override
  Future<void> openSettings() => FlutterContacts.permissions.openSettings();

  @override
  Future<List<ContactItem>> loadContacts() async {
    // Всё нужное для списка и деталей читаем одним запросом,
    // чтобы экран деталей не обращался к адресной книге.
    final contacts = await FlutterContacts.getAll(
      properties: {
        ContactProperty.phone,
        ContactProperty.email,
        ContactProperty.organization,
        ContactProperty.address,
        ContactProperty.website,
        ContactProperty.event,
        ContactProperty.note,
      },
    );
    return contacts.map(_toItem).toList();
  }

  static AccessStatus _map(PermissionStatus status) => switch (status) {
    // limited — iOS 18+, пользователь выбрал часть контактов.
    PermissionStatus.granted || PermissionStatus.limited => AccessStatus.granted,
    PermissionStatus.denied || PermissionStatus.notDetermined => AccessStatus.denied,
    PermissionStatus.permanentlyDenied ||
    PermissionStatus.restricted => AccessStatus.permanentlyDenied,
  };

  static ContactItem _toItem(Contact c) {
    final phones = [...c.phones]
      ..sort((a, b) => (b.isPrimary == true ? 1 : 0) - (a.isPrimary == true ? 1 : 0));
    return ContactItem(
      id: c.id ?? '',
      name: c.displayName?.trim() ?? '',
      phones: _nonEmpty(phones.map((p) => p.number)),
      emails: _nonEmpty(c.emails.map((e) => e.address)),
      organizations: _nonEmpty(
        c.organizations.map((o) => _join([o.name, o.departmentName, o.jobTitle], ', ')),
      ),
      addresses: _nonEmpty(
        c.addresses.map(
          (a) => a.formatted ??
              _join([a.street, a.city, a.state, a.postalCode, a.country], ', '),
        ),
      ),
      websites: _nonEmpty(c.websites.map((w) => w.url)),
      dates: c.events.map(_formatDate).toList(),
      notes: _nonEmpty(c.notes.map((n) => n.note)),
    );
  }

  static String _formatDate(Event e) {
    String two(int v) => v.toString().padLeft(2, '0');
    final date = '${two(e.day)}.${two(e.month)}';
    return e.year == null ? date : '$date.${e.year}';
  }

  static String _join(List<String?> parts, String separator) =>
      parts.whereType<String>().map((s) => s.trim()).where((s) => s.isNotEmpty).join(separator);

  static List<String> _nonEmpty(Iterable<String> values) =>
      values.map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
}
