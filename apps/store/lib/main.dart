import 'package:flutter/material.dart';
import 'package:foodline_core/foodline_core.dart';

import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final api = ApiClient(baseUrl: AppConfig.apiBaseUrl, tokens: SecureTokenStore('store_token'));
  final push = PushService(api: api, app: 'store');
  await push.init();
  runApp(StoreApp(api: api, push: push, prefs: SecureTokenStore('store_id')));
}
