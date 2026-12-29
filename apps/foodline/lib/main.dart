import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foodline_core/foodline_core.dart';

import 'root.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // One app, two kinds of account. Each keeps its own session.
  final store = ApiClient(baseUrl: AppConfig.apiBaseUrl, tokens: SecureTokenStore('store_token'));
  final rider = ApiClient(baseUrl: AppConfig.apiBaseUrl, tokens: SecureTokenStore('rider_token'));
  await appLook.load(SecureTokenStore('look'));
  final push = PushService(api: store, app: 'store');
  await push.init();
  runApp(FoodlineRoot(storeApi: store, riderApi: rider, push: push, roleStore: SecureTokenStore('role'), prefs: SecureTokenStore('store_id')));
  // Ask as soon as the app opens, not only after sign-in: a new phone should not stay silent.
  unawaited(push.askPermission());
}
