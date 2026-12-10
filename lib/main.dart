import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'data/account_store.dart';
import 'data/chat_api.dart';
import 'data/draft_store.dart';
import 'data/file_store.dart';
import 'data/session_storage.dart';
import 'platform/network_status.dart';
import 'platform/notifier.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  // Кэш не в каталоге временных файлов: система не должна стирать его сама.
  final dir = await getApplicationSupportDirectory();
  final (notifier, launchTarget) = await LocalNotifier.create();
  runApp(
    ChatApp(
      api: ChatApi(http.Client()),
      sessionStorage: const SessionStorage(),
      drafts: DraftStore(prefs),
      accounts: AccountStorage(IoFileStore(dir)),
      notifier: notifier,
      network: DeviceNetworkStatus(),
      launchTarget: launchTarget,
    ),
  );
}
