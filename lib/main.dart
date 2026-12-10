import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'data/chat_api.dart';
import 'data/draft_store.dart';
import 'data/session_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(
    ChatApp(
      api: ChatApi(http.Client()),
      sessionStorage: const SessionStorage(),
      drafts: DraftStore(prefs),
    ),
  );
}
