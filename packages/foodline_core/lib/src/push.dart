import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'api_client.dart';
import 'config.dart';

/// Android channel ids; the server picks one per message (src/lib/fcm.ts).
const urgentChannelId = 'urgent';
const generalChannelId = 'general';

/// Push notifications. Without Firebase settings in the build, every method quietly does nothing and the app still
/// works (it just refreshes while open).
class PushService {
  PushService({required this.api, required this.app});

  /// Which account this phone is registered for; changed by [use] when the person picks the other role.
  ApiClient api;
  String app; // "store" | "rider"

  void use(ApiClient client, String role) {
    api = client;
    app = role;
  }

  final _local = FlutterLocalNotificationsPlugin();
  final _messages = StreamController<void>.broadcast();
  final _taps = StreamController<String>.broadcast();
  bool _ready = false;
  String? _token;

  /// A push arrived while the app is open: refresh.
  Stream<void> get messages => _messages.stream;

  /// The user tapped a notification; the value is the server's `url`, e.g. "/admin/sessions".
  Stream<String> get taps => _taps.stream;

  bool get isAvailable => _ready;

  Future<void> init() async {
    final apiKey = Platform.isIOS ? AppConfig.firebaseApiKeyIos : AppConfig.firebaseApiKeyAndroid;
    final appId = Platform.isIOS ? AppConfig.firebaseAppIdIos : AppConfig.firebaseAppIdAndroid;
    if (apiKey.isEmpty || appId.isEmpty || AppConfig.firebaseProjectId.isEmpty) return;
    try {
      await Firebase.initializeApp(
        options: FirebaseOptions(
          apiKey: apiKey,
          appId: appId,
          projectId: AppConfig.firebaseProjectId,
          messagingSenderId: AppConfig.firebaseSenderId,
        ),
      );
      await _local.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
        ),
        onDidReceiveNotificationResponse: (r) => _taps.add(r.payload ?? ''),
      );
      final android = _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await android?.createNotificationChannel(const AndroidNotificationChannel(
        urgentChannelId,
        'งานด่วน (ออเดอร์ / งานส่งใหม่)',
        description: 'เสียงดังต่อเนื่อง สำหรับสิ่งที่ต้องกดรับ',
        importance: Importance.max,
        sound: RawResourceAndroidNotificationSound('alert'),
        audioAttributesUsage: AudioAttributesUsage.notificationRingtone,
      ));
      await android?.createNotificationChannel(const AndroidNotificationChannel(
        generalChannelId,
        'ความเคลื่อนไหวทั่วไป',
        importance: Importance.high,
      ));
      await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);
      FirebaseMessaging.onMessage.listen(_showForeground);
      FirebaseMessaging.onMessageOpenedApp.listen((m) => _taps.add('${m.data['url'] ?? ''}'));
      // Classic FCM tokens: the server sends to `token`.
      // ignore: deprecated_member_use
      FirebaseMessaging.instance.onTokenRefresh.listen((t) => _register(t));
      _ready = true;
    } catch (e) {
      debugPrint('push unavailable: $e');
    }
  }

  /// Android does not show notifications for an app that is open, so show them ourselves. iOS does it natively.
  Future<void> _showForeground(RemoteMessage m) async {
    _messages.add(null);
    final n = m.notification;
    if (n == null || Platform.isIOS) return;
    final urgent = m.data['urgent'] == '1';
    await _local.show(
      id: (m.data['tag'] ?? m.messageId ?? n.title).hashCode & 0x7fffffff,
      title: n.title,
      body: n.body,
      payload: '${m.data['url'] ?? ''}',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          urgent ? urgentChannelId : generalChannelId,
          urgent ? 'งานด่วน (ออเดอร์ / งานส่งใหม่)' : 'ความเคลื่อนไหวทั่วไป',
          importance: urgent ? Importance.max : Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => Platform.isAndroid ? _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>() : null;

  /// Whether the phone lets this app show notifications; null where that cannot be told.
  Future<bool?> allowed() async {
    try {
      if (Platform.isAndroid) return await _android?.areNotificationsEnabled();
      if (Platform.isIOS && _ready) {
        final status = (await FirebaseMessaging.instance.getNotificationSettings()).authorizationStatus;
        // Not asked yet is not the same as turned off.
        return status == AuthorizationStatus.notDetermined ? null : status != AuthorizationStatus.denied;
      }
      return null;
    } catch (e) {
      debugPrint('notification permission unknown: $e');
      return null;
    }
  }

  /// Shows the phone's own question. False means it is still blocked.
  Future<bool> askPermission() async {
    try {
      if (Platform.isAndroid) return await _android?.requestNotificationsPermission() ?? true;
      if (Platform.isIOS && _ready) return (await FirebaseMessaging.instance.requestPermission()).authorizationStatus != AuthorizationStatus.denied;
      return true;
    } catch (e) {
      debugPrint('notification permission failed: $e');
      return true;
    }
  }

  /// Ask permission and tell the server about this phone. Call after sign-in.
  Future<void> register() async {
    if (!_ready) return;
    try {
      await FirebaseMessaging.instance.requestPermission();
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await _register(token);
      if (initial != null) _taps.add('${initial.data['url'] ?? ''}');
    } catch (e) {
      debugPrint('push registration failed: $e');
    }
  }

  Future<void> _register(String token) async {
    _token = token;
    try {
      await api.post('/api/mobile/devices', {'app': app, 'token': token, 'platform': Platform.isIOS ? 'ios' : 'android'});
    } on ApiException catch (e) {
      debugPrint('push registration failed: $e');
    }
  }

  /// Asks the server to send this account a test notification after [delaySeconds], long enough to close the app.
  /// Returns what to tell the user.
  Future<String> sendTest({int delaySeconds = 8}) async {
    final data = await api.post('/api/push/test', {'audience': app == 'store' ? 'admin' : 'rider', 'delaySeconds': delaySeconds});
    if (data['configured'] != true) return 'เซิร์ฟเวอร์ยังไม่ได้ตั้งค่าแจ้งเตือน';
    if (data['devices'] == 0) return 'เครื่องนี้ยังไม่ได้ลงทะเบียน ลองออกจากระบบแล้วเข้าใหม่';
    if (data['sent'] == 0) return 'ส่งไม่สำเร็จ ลองใหม่อีกครั้ง';
    return 'ส่งแจ้งเตือนทดสอบแล้ว';
  }

  Future<void> unregister() async {
    final token = _token;
    if (token != null) await api.delete('/api/mobile/devices', {'token': token});
  }
}
