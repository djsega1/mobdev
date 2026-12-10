import 'package:connectivity_plus/connectivity_plus.dart';

/// Есть ли у устройства сеть. Сеть не гарантирует доступность сервера,
/// но её отсутствие точно означает, что запрос не пройдёт.
abstract interface class NetworkStatus {
  Future<bool> isOnline();

  /// Изменения состояния, без повторов подряд.
  Stream<bool> get changes;
}

/// [NetworkStatus] на connectivity_plus.
class DeviceNetworkStatus implements NetworkStatus {
  final _connectivity = Connectivity();

  static bool _online(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);

  @override
  Future<bool> isOnline() async {
    try {
      return _online(await _connectivity.checkConnectivity());
    } on Object {
      // Плагин недоступен: пусть решит сам запрос.
      return true;
    }
  }

  @override
  Stream<bool> get changes =>
      _connectivity.onConnectivityChanged.map(_online).distinct();
}
