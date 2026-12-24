import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodline_core/foodline_core.dart';
import 'package:foodline/auth/signup_page.dart';
import 'package:foodline/rider/rider_app.dart';

/// A tiny in-memory backend with the same shapes as the real API.
class FakeServer implements HttpClientAdapter {
  String status = 'active';
  bool online = false;
  String? jobStatus; // null = offer not taken yet
  final calls = <String>[];
  Map<String, Object?>? registered;

  Object _handle(RequestOptions o) {
    calls.add('${o.method} ${o.path}');
    final path = o.path;
    if (path == '/api/mobile/auth/social') return {'google': false, 'phoneOtp': false};
    if (path == '/api/rider-app/login') return {'token': 't'};
    if (path == '/api/rider-app/zones') return [{'id': 3, 'name': 'ในเมือง'}];
    if (path == '/api/mobile/signup') {
      status = 'pending_review';
      registered = Map<String, Object?>.from(o.data as Map);
      return {'token': 'new'};
    }
    if (path.startsWith('/api/mobile/auth')) return {'token': 't2'};
    if (path == '/api/rider-app/me') {
      return {
        'id': 1,
        'displayName': 'สมชาย',
        'phone': '0812345678',
        'status': status,
        'isOnline': online,
        'currentZoneId': online ? 3 : null,
        'zones': [{'id': 3, 'name': 'ในเมือง'}],
      };
    }
    if (path == '/api/rider-app/toggle-online') {
      online = (o.data as Map)['isOnline'] as bool;
      return <String, Object>{};
    }
    if (path == '/api/rider-app/jobs') {
      if (jobStatus == null) {
        return {
          'current': null,
          'offers': online
              ? [{'jobId': 9, 'storeName': 'ครัวป้า', 'address': '99 ซอยสาม', 'fee': 35, 'distanceKm': 1.4, 'itemCount': 2}]
              : <Object>[],
        };
      }
      return {
        'offers': <Object>[],
        'current': jobStatus == 'delivered'
            ? null
            : {
                'id': 9,
                'status': jobStatus,
                'store': {'name': 'ครัวป้า', 'latitude': 13.7, 'longitude': 100.5},
                'order': {
                  'id': 77,
                  'address': '99 ซอยสาม',
                  'deliveryFee': 35,
                  'totalAmount': 155,
                  'customerName': 'คุณเอ',
                  'customerPhone': '0899999999',
                  'items': [{'name': 'ข้าวผัด', 'qty': 2}],
                },
              },
      };
    }
    if (path.endsWith('/claim')) {
      jobStatus = 'claimed';
      return <String, Object>{};
    }
    if (path.endsWith('/progress')) {
      jobStatus = {'arrived': 'arrived_at_store', 'picked_up': 'picked_up', 'delivered': 'delivered'}[(o.data as Map)['action']];
      return <String, Object>{};
    }
    return <String, Object>{};
  }

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async => ResponseBody.fromString(
        jsonEncode({'success': true, 'data': _handle(o)}),
        200,
        headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
      );

  @override
  void close({bool force = false}) {}
}

Future<void> settle(WidgetTester tester) async {
  // Spinners animate forever and the job list polls, so pumpAndSettle would never finish.
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> start(WidgetTester tester, FakeServer server, {String? token}) async {
  // A phone, not the default 800x600 window.
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final api = ApiClient(baseUrl: 'https://x.test', tokens: MemoryTokenStore(token), dio: Dio()..httpClientAdapter = server);
  await tester.pumpWidget(RiderApp(api: api, push: PushService(api: api, app: 'rider')));
  await settle(tester);
}

Future<void> swipe(WidgetTester tester) async {
  await tester.drag(find.byIcon(Icons.keyboard_double_arrow_right), const Offset(800, 0));
  await settle(tester);
}

void main() {
  setUp(() {
    // Plugins have no implementation in tests.
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final name in ['xyz.luan/audioplayers', 'xyz.luan/audioplayers.global']) {
      messenger.setMockMethodCallHandler(MethodChannel(name), (_) async => null);
    }
  });

  testWidgets('sign in, go online, take a job and deliver it', (tester) async {
    final server = FakeServer();
    await start(tester, server);
    await tester.enterText(find.byKey(const Key('phone')), '0812345678');
    await tester.enterText(find.byKey(const Key('password')), 'secret123');
    await tester.tap(find.text('เข้าสู่ระบบ'));
    await settle(tester);
    expect(find.text('ออฟไลน์'), findsOneWidget);

    await tester.tap(find.byKey(const Key('online')));
    await settle(tester);
    expect(find.text('ครัวป้า'), findsOneWidget);
    expect(find.text('฿35'), findsOneWidget);

    await swipe(tester);
    expect(find.text('ไปรับอาหารที่ร้าน'), findsOneWidget);
    await swipe(tester);
    expect(find.text('ตรวจอาหารแล้วรับของ'), findsOneWidget);

    // Pickup is blocked until every item is ticked.
    expect(find.textContaining('ติ๊กตรวจอาหารให้ครบก่อน'), findsOneWidget);
    await swipe(tester);
    expect(server.jobStatus, 'arrived_at_store');
    await tester.ensureVisible(find.text('2 × ข้าวผัด'));
    await tester.pump();
    await tester.tap(find.text('2 × ข้าวผัด'));
    await settle(tester);
    await swipe(tester);
    expect(find.text('ไปส่งลูกค้า'), findsOneWidget);
    await swipe(tester);
    expect(server.jobStatus, 'delivered');
    expect(find.textContaining('ยังไม่มีงานใหม่'), findsOneWidget, reason: 'free for the next job');
  });

  testWidgets('an unapproved rider only sees the waiting screen', (tester) async {
    final server = FakeServer()..status = 'pending_review';
    await start(tester, server, token: 't');
    expect(find.textContaining('รอการอนุมัติ'), findsOneWidget);
    expect(server.calls, isNot(contains('GET /api/rider-app/jobs')));
  });

  testWidgets('a new rider signs up with identity photos and waits for approval', (tester) async {
    final server = FakeServer();
    tester.view.physicalSize = const Size(1170, 6000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final api = ApiClient(baseUrl: 'https://x.test', tokens: MemoryTokenStore(), dio: Dio()..httpClientAdapter = server);
    String? token;
    await tester.pumpWidget(MaterialApp(home: SignupPage(kind: 'rider', api: api, onToken: (t) => token = t, pickImage: () async => [1, 2, 3])));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('fullName')), 'ใหม่ มาแรง');
    await tester.enterText(find.byKey(const Key('signupPhone')), '081-234-5678');
    await tester.enterText(find.byKey(const Key('signupPassword')), 'secret123');
    await tester.enterText(find.byKey(const Key('idNumber')), '1101700230708');
    Future<void> tap(Finder f) async {
      await tester.ensureVisible(f);
      await tester.tap(f);
      await settle(tester);
    }

    await tap(find.text('ในเมือง'));
    await tap(find.byKey(const Key('submitSignup')));
    expect(server.registered, isNull, reason: 'no photos, nothing is sent');
    await tap(find.byKey(const Key('idPhoto')));
    await tap(find.byKey(const Key('selfiePhoto')));
    await tap(find.byKey(const Key('consent')));
    // Let the earlier warning leave the screen before pressing the button again.
    await tester.pump(const Duration(seconds: 5));
    await tap(find.byKey(const Key('submitSignup')));
    expect(server.registered?['zoneIds'], [3]);
    expect(server.registered?['idImage'], 'AQID');
    expect(server.registered?['consent'], true);
    expect(token, 'new');
  });

  test('national id check digit', () {
    expect(isThaiNationalId('1101700230709'), isFalse);
    expect(isThaiNationalId('1234567890121'), isTrue);
    expect(isThaiNationalId('123'), isFalse);
  });

  testWidgets('deleting the account asks twice and ends the session', (tester) async {
    final server = FakeServer();
    await start(tester, server, token: 't');
    await tester.tap(find.text('บัญชี'));
    await settle(tester);
    await tester.ensureVisible(find.text('ลบบัญชี'));
    await tester.tap(find.text('ลบบัญชี'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'ลบบัญชี'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'secret123');
    await tester.tap(find.widgetWithText(FilledButton, 'ลบบัญชี'));
    await settle(tester);
    expect(server.calls, contains('DELETE /api/rider-app/me'));
    expect(find.text('ลบบัญชีเรียบร้อยแล้ว'), findsOneWidget);
  });
}
