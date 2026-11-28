import 'package:flutter/foundation.dart';

import '../data/contact_item.dart';
import '../data/contacts_repository.dart';

enum ContactsStatus { loading, loaded, denied, permanentlyDenied, error }

/// Состояние экрана контактов: доступ, загруженный список, поиск и сортировка.
///
/// Адресная книга читается только при получении доступа или по кнопке «Повторить».
/// Поиск и сортировка работают с уже загруженным списком.
class ContactsController extends ChangeNotifier {
  ContactsController(this._repository);

  final ContactsRepository _repository;

  ContactsStatus _status = ContactsStatus.loading;
  List<ContactItem> _sorted = const []; // все контакты, по возрастанию имени
  List<ContactItem> _visible = const [];
  String _query = '';
  bool _ascending = true;
  bool _busy = false;

  ContactsStatus get status => _status;
  List<ContactItem> get contacts => _visible;
  int get totalCount => _sorted.length;
  String get query => _query;
  bool get ascending => _ascending;

  /// Первый запуск: запросить доступ и загрузить контакты.
  Future<void> start() => _requestAndLoad();

  /// Кнопка на экране без доступа или с ошибкой.
  Future<void> requestAccess() async {
    if (_status == ContactsStatus.permanentlyDenied) {
      // Системный запрос больше не покажется — открываем настройки.
      // Результат проверим в onResume, когда пользователь вернётся.
      await _repository.openSettings();
      return;
    }
    await _requestAndLoad();
  }

  /// Приложение вернулось на передний план (например, из настроек).
  Future<void> onResume() async {
    if (_busy) return; // идёт системный запрос или загрузка
    final AccessStatus access;
    try {
      access = await _repository.checkAccess();
    } catch (_) {
      return;
    }
    final noAccess =
        _status == ContactsStatus.denied || _status == ContactsStatus.permanentlyDenied;
    if (access == AccessStatus.granted) {
      // Доступ выдали в настройках. Если контакты уже загружены, ничего не делаем.
      if (noAccess) await _load();
    } else if (!noAccess) {
      // Доступ отозвали, пока приложение было в фоне.
      _sorted = const [];
      _status = access == AccessStatus.permanentlyDenied
          ? ContactsStatus.permanentlyDenied
          : ContactsStatus.denied;
      _updateVisible();
    }
  }

  void setQuery(String value) {
    if (value == _query) return;
    _query = value;
    _updateVisible();
  }

  void toggleSort() {
    _ascending = !_ascending;
    _updateVisible();
  }

  Future<void> _requestAndLoad() async {
    if (_busy) return;
    _busy = true;
    try {
      _status = ContactsStatus.loading;
      notifyListeners();
      final AccessStatus access;
      try {
        access = await _repository.requestAccess();
      } catch (_) {
        _status = ContactsStatus.error;
        notifyListeners();
        return;
      }
      switch (access) {
        case AccessStatus.granted:
          await _load();
        case AccessStatus.denied:
          _status = ContactsStatus.denied;
          notifyListeners();
        case AccessStatus.permanentlyDenied:
          _status = ContactsStatus.permanentlyDenied;
          notifyListeners();
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _load() async {
    final wasBusy = _busy;
    _busy = true;
    _status = ContactsStatus.loading;
    notifyListeners();
    try {
      final items = await _repository.loadContacts();
      // Сортируем один раз; обратный порядок — это тот же список задом наперёд.
      _sorted = items..sort((a, b) => a.searchKey.compareTo(b.searchKey));
      _status = ContactsStatus.loaded;
    } catch (_) {
      _sorted = const [];
      _status = ContactsStatus.error;
    } finally {
      _busy = wasBusy;
    }
    _updateVisible();
  }

  void _updateVisible() {
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty ? _sorted : _sorted.where((c) => c.searchKey.contains(q));
    _visible = _ascending ? filtered.toList() : filtered.toList().reversed.toList();
    notifyListeners();
  }
}
