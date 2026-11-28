import 'package:contacts_app/data/contact_item.dart';
import 'package:contacts_app/data/contacts_repository.dart';

/// Адресная книга в памяти. Считает обращения, чтобы проверять отсутствие лишних загрузок.
class FakeRepository implements ContactsRepository {
  FakeRepository({
    this.contacts = const [],
    this.access = AccessStatus.granted,
    AccessStatus? requestResult,
  }) : requestResult = requestResult ?? access;

  List<ContactItem> contacts;

  /// Что возвращает checkAccess (то, что видно в настройках).
  AccessStatus access;

  /// Что пользователь ответит на системный запрос.
  AccessStatus requestResult;

  bool failLoad = false;
  int loadCount = 0;
  int requestCount = 0;
  int settingsCount = 0;

  @override
  Future<AccessStatus> checkAccess() async => access;

  @override
  Future<AccessStatus> requestAccess() async {
    requestCount++;
    access = requestResult;
    return access;
  }

  @override
  Future<void> openSettings() async => settingsCount++;

  @override
  Future<List<ContactItem>> loadContacts() async {
    loadCount++;
    if (failLoad) throw Exception('read failed');
    return [...contacts];
  }
}

List<ContactItem> sampleContacts() => [
  ContactItem(id: '1', name: 'Борис', phones: ['+7 900 000-00-02']),
  ContactItem(
    id: '2',
    name: 'Анна',
    phones: ['+7 900 000-00-01', '+7 900 000-00-11'],
    emails: ['anna@mail.ru'],
    organizations: ['ИТМО'],
  ),
  ContactItem(id: '3', name: 'Вера'),
  ContactItem(id: '4', name: 'Аркадий', emails: ['ark@mail.ru']),
];
