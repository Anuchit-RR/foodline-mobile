/// Build-time settings, passed with `--dart-define-from-file=config.json` (see config.example.json).
class AppConfig {
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'https://foodline-app.vercel.app');

  static const firebaseApiKeyAndroid = String.fromEnvironment('FIREBASE_API_KEY_ANDROID');
  static const firebaseApiKeyIos = String.fromEnvironment('FIREBASE_API_KEY_IOS');
  static const firebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const firebaseSenderId = String.fromEnvironment('FIREBASE_SENDER_ID');

  /// LINE Login channel for "sign in with LINE"; the button stays hidden without it.
  static const lineLoginChannelId = String.fromEnvironment('LINE_LOGIN_CHANNEL_ID');

  /// Each app has its own Firebase app id per platform.
  static const firebaseAppIdAndroid = String.fromEnvironment('FIREBASE_APP_ID_ANDROID');
  static const firebaseAppIdIos = String.fromEnvironment('FIREBASE_APP_ID_IOS');
}
