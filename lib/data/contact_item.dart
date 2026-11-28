/// Контакт в том виде, в котором его показывает приложение.
///
/// Не зависит от плагина, поэтому логику можно тестировать без устройства.
class ContactItem {
  ContactItem({
    required this.id,
    required this.name,
    this.phones = const [],
    this.emails = const [],
    this.organizations = const [],
    this.addresses = const [],
    this.websites = const [],
    this.dates = const [],
    this.notes = const [],
  }) : searchKey = name.toLowerCase();

  final String id;

  /// Пустая строка, если у контакта нет имени.
  final String name;

  /// Основной номер стоит первым.
  final List<String> phones;
  final List<String> emails;

  // Дополнительные поля: показываются на экране деталей, если есть.
  final List<String> organizations;
  final List<String> addresses;
  final List<String> websites;
  final List<String> dates;
  final List<String> notes;

  /// Имя в нижнем регистре, считается один раз для поиска и сортировки.
  final String searchKey;

  String? get primaryPhone => phones.isEmpty ? null : phones.first;
  bool get hasEmail => emails.isNotEmpty;
}
