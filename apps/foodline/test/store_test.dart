import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodline_core/foodline_core.dart';
import 'package:foodline/store/store_app.dart';

class FakeServer implements HttpClientAdapter {
  String orderStatus = 'pending';
  List<String> permissions = ['orders', 'sessions', 'menus'];
  String role = 'store_admin';
  bool menuOn = true;
  String billStatus = 'bill_requested';
  Map? storePatch;
  Map? paid;
  Map? newMenu;
  final calls = <String>[];

  Object _handle(RequestOptions o) {
    calls.add('${o.method} ${o.path}');
    final p = o.path;
    if (p == '/api/admin/me') return {'id': 1, 'email': 'a@b.c', 'role': role, 'displayName': 'เจ้าของ', 'navPermissions': permissions};
    if (p.startsWith('/api/mobile/auth')) return {'token': 't'};
    if (p == '/api/stores') return [{'id': 2, 'name': 'ครัวป้า', 'code': 'krua', 'isOpen': true, 'deliveryEnabled': true}];
    if (p == '/api/orders') {
      return [
        {
          'id': 41,
          'status': orderStatus,
          'orderType': 'delivery',
          'totalAmount': 155,
          'address': '99 ซอยสาม',
          'contactPhone': '0812345678',
          'items': [{'qty': 2, 'calculatedPrice': 120, 'menu': {'name': 'ข้าวผัด'}, 'pricingDetailJson': {'selectedOptions': [{'name': 'ไข่ดาว'}]}}],
        }
      ];
    }
    if (p == '/api/orders/41') {
      orderStatus = (o.data as Map)['status'] as String;
      return <String, Object>{};
    }
    if (p == '/api/mobile/store/summary') return {'orders': 3, 'pending': 1, 'sales': 900};
    if (p == '/api/sessions') return [{'id': 5, 'status': billStatus, 'totalAmount': 200, 'tableNumber': '7', '_count': {'orders': 1}}];
    if (p == '/api/sessions/5') {
      return {'id': 5, 'status': billStatus, 'totalAmount': 200, 'tableNumber': '7', 'orders': [{'items': [{'qty': 1, 'calculatedPrice': 200, 'menu': {'name': 'ต้มยำ'}}]}]};
    }
    if (p == '/api/pos/checkout' && o.method == 'POST') {
      billStatus = 'paid';
      paid = o.data as Map;
      return {'number': 1, 'total': 200, 'changeDue': 300};
    }
    if (p == '/api/pos/settings') return {'storeName': 'ครัวป้า', 'canEdit': true};
    if (p == '/api/stores/2' && o.method == 'PATCH') {
      storePatch = o.data as Map;
      return <String, Object>{};
    }
    if (p == '/api/menus' && o.method == 'POST') {
      newMenu = o.data as Map;
      return <String, Object>{};
    }
    if (p == '/api/categories' || p == '/api/option-groups') return <Object>[];
    if (p == '/api/menus') return [{'id': 8, 'name': 'ข้าวผัด', 'basePrice': 60, 'isAvailable': menuOn}];
    if (p == '/api/menus/8') {
      menuOn = (o.data as Map)['isAvailable'] as bool;
      return <String, Object>{};
    }
    if (p.endsWith('/app-settings')) return {'lineStaffAlerts': true};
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

class FakeAlarm extends Alarm {
  bool ringing = false;
  @override
  Future<void> play({bool loop = false}) async => ringing = true;
  @override
  Future<void> stop() async => ringing = false;
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<FakeAlarm> start(WidgetTester tester, FakeServer server) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final api = ApiClient(baseUrl: 'https://x.test', tokens: MemoryTokenStore('t'), dio: Dio()..httpClientAdapter = server);
  final alarm = FakeAlarm();
  await tester.pumpWidget(StoreApp(api: api, push: PushService(api: api, app: 'store'), prefs: MemoryTokenStore(), alarm: alarm));
  await settle(tester);
  return alarm;
}

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(NavigationDestination, label));
  await settle(tester);
}

/// Ends the app so polling timers do not outlive the test.
Future<void> finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('a new order rings until it is accepted, then walks to ready', (tester) async {
    final server = FakeServer();
    final alarm = await start(tester, server);
    expect(find.text('ยอดขายวันนี้'), findsOneWidget);
    expect(find.text('฿900'), findsOneWidget);
    await openTab(tester, 'ออเดอร์');
    expect(find.text('#41 · จัดส่ง'), findsOneWidget);
    expect(find.text('ไข่ดาว'), findsOneWidget);
    expect(find.text('วันนี้ 3 ออเดอร์ · ฿900'), findsOneWidget);
    expect(alarm.ringing, isTrue);

    await tester.tap(find.text('รับออเดอร์'));
    await settle(tester);
    expect(server.orderStatus, 'accepted');
    expect(alarm.ringing, isFalse);

    await tester.tap(find.textContaining('กำลังทำ'));
    await settle(tester);
    await tester.tap(find.text('เริ่มทำ'));
    await settle(tester);
    await tester.tap(find.text('พร้อมส่ง (เรียกไรเดอร์)'));
    await settle(tester);
    expect(server.orderStatus, 'ready');
    await finish(tester);
  });

  testWidgets('the alarm can be silenced, and rejecting asks first', (tester) async {
    final server = FakeServer();
    final alarm = await start(tester, server);
    await openTab(tester, 'ออเดอร์');
    await tester.tap(find.text('ปิดเสียง'));
    await settle(tester);
    expect(alarm.ringing, isFalse);
    expect(server.orderStatus, 'pending');

    await tester.tap(find.text('ปฏิเสธ'));
    await settle(tester);
    await tester.tap(find.text('ไม่'));
    await settle(tester);
    expect(server.orderStatus, 'pending');
    await tester.tap(find.text('ปฏิเสธ'));
    await settle(tester);
    await tester.tap(find.text('ยกเลิกออเดอร์'));
    await settle(tester);
    expect(server.orderStatus, 'rejected');
    await finish(tester);
  });

  testWidgets('order detail, a table bill paid in cash, and a sold-out switch', (tester) async {
    final server = FakeServer();
    await start(tester, server);
    await openTab(tester, 'ออเดอร์');
    await tester.tap(find.text('#41 · จัดส่ง'));
    await settle(tester);
    expect(find.text('0812345678'), findsOneWidget);
    await tester.pageBack();
    await settle(tester);

    await tester.tap(find.text('ขาย/บิล'));
    await settle(tester);
    await tester.tap(find.text('โต๊ะ 7 · เรียกเก็บเงิน'));
    await settle(tester);
    await tester.tap(find.text('รับเงิน ฿200'));
    await settle(tester);
    await tester.tap(find.widgetWithText(ActionChip, '฿500'));
    await settle(tester);
    expect(find.text('ทอน ฿300'), findsOneWidget);
    await tester.tap(find.text('ยืนยันรับเงิน ฿200'));
    await settle(tester);
    expect(server.billStatus, 'paid');
    expect(server.paid, containsPair('received', 500));
    expect(find.text('ใบเสร็จ #1 · ฿200'), findsOneWidget);
    await tester.tap(find.text('ขายต่อ'));
    await settle(tester);
    await tester.pageBack();
    await settle(tester);

    await openTab(tester, 'เมนู');
    await tester.tap(find.byType(Switch).first);
    await settle(tester);
    expect(server.menuOn, isFalse);
    await finish(tester);
  });

  testWidgets('tabs follow the permissions set on the web', (tester) async {
    final server = FakeServer()
      ..role = 'store_staff'
      ..permissions = ['orders'];
    await start(tester, server);
    expect(find.text('ขาย/บิล'), findsNothing);
    expect(find.text('เมนู'), findsNothing);
    expect(find.text('จัดการ'), findsOneWidget);
    await openTab(tester, 'จัดการ');
    expect(find.text('ข้อมูลร้าน'), findsNothing, reason: 'staff do not edit the shop');
    await finish(tester);
  });

  testWidgets('a settings form sends only what was changed', (tester) async {
    final server = FakeServer()..permissions = ['stores'];
    await start(tester, server);
    await openTab(tester, 'จัดการ');
    await tester.tap(find.text('ตั้งค่าร้าน'));
    await settle(tester);
    await tester.tap(find.text('ข้อมูลร้าน'));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('name')), 'ครัวป้าสาขาใหม่');
    await tester.tap(find.text('บันทึก'));
    await settle(tester);
    expect(server.storePatch, {'name': 'ครัวป้าสาขาใหม่'});
    await finish(tester);
  });

  testWidgets('a new menu item is created with its price', (tester) async {
    final server = FakeServer()..permissions = ['menus'];
    await start(tester, server);
    await openTab(tester, 'เมนู');
    await tester.tap(find.text('เพิ่มเมนู'));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('menu-name')), 'ผัดไทย');
    await tester.enterText(find.byKey(const Key('menu-price')), '70');
    await tester.tap(find.text('บันทึก'));
    await settle(tester);
    expect(server.newMenu?['name'], 'ผัดไทย');
    expect(server.newMenu?['basePrice'], 70);
    expect(server.newMenu?['storeId'], 2);
    expect(server.newMenu?.containsKey('imageUrl'), isFalse);
    await finish(tester);
  });

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMessageHandler(
      'dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.toggle',
      (_) async => const StandardMessageCodec().encodeMessage(<Object?>[null]),
    );
  });
}
