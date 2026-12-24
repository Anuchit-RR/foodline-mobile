// Drives the real app against a real (local) backend that holds one new delivery order.
//   flutter drive --driver=test_driver/integration_test.dart --target=integration_test/store_flow_test.dart \
//     --dart-define=API_BASE_URL=http://127.0.0.1:3100 --dart-define=TEST_EMAIL=... --dart-define=TEST_PASSWORD=...
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodline_core/foodline_core.dart';
import 'package:integration_test/integration_test.dart';
import 'package:foodline/main.dart' as app;

import 'support.dart';

const email = String.fromEnvironment('TEST_EMAIL');
const password = String.fromEnvironment('TEST_PASSWORD');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('take a new order to "ready" so a rider is called', (tester) async {
    await app.main();
    await waitFor(tester, find.byWidgetPredicate((w) => w.key == const Key('email') || w is NavigationBar || w is BrandMark));
    if (find.text('เลือกวิธีใช้งานของคุณ').evaluate().isNotEmpty) await tap(tester, find.text('ร้านค้า'));
    await waitFor(tester, find.byWidgetPredicate((w) => w.key == const Key('email') || w is NavigationBar));
    if (find.byKey(const Key('email')).evaluate().isNotEmpty) {
      await shot(binding, tester, 'store-1-login');
      await tester.enterText(find.byKey(const Key('email')), email);
      await tester.enterText(find.byKey(const Key('password')), password);
      await tap(tester, find.text('เข้าสู่ระบบ'));
    }
    await waitFor(tester, find.byType(NavigationBar));
    await waitFor(tester, find.text('ยอดขายวันนี้'));
    await tester.pump(const Duration(seconds: 3));
    await shot(binding, tester, 'store-2-home');
    await tap(tester, find.widgetWithText(NavigationDestination, 'ออเดอร์'));
    await waitFor(tester, find.text('รับออเดอร์'));
    await shot(binding, tester, 'store-2-new-order');
    await tap(tester, find.textContaining('· จัดส่ง'));
    await waitFor(tester, find.text('0891234567'));
    await shot(binding, tester, 'store-3-detail');
    await tester.pageBack();
    await tap(tester, find.text('รับออเดอร์'));
    await tap(tester, find.textContaining('กำลังทำ'));
    await tap(tester, find.text('เริ่มทำ'));
    await tap(tester, find.text('พร้อมส่ง (เรียกไรเดอร์)'));
    await tap(tester, find.textContaining('พร้อม/ส่ง'));
    await waitFor(tester, find.textContaining('กำลังหาไรเดอร์'));
    await shot(binding, tester, 'store-4-calling-rider');
    await tap(tester, find.widgetWithText(NavigationDestination, 'เมนู'));
    await waitFor(tester, find.text('ต้มยำกุ้ง'));
    await shot(binding, tester, 'store-5-menu');
    await tap(tester, find.text('ต้มยำกุ้ง'));
    await waitFor(tester, find.byKey(const Key('menu-name')));
    await shot(binding, tester, 'store-5b-menu-edit');
    await tester.pageBack();
    await tester.pump(const Duration(seconds: 1));
    await tap(tester, find.widgetWithText(NavigationDestination, 'จัดการ'));
    await waitFor(tester, find.text('ข้อมูลร้าน'));
    await shot(binding, tester, 'store-6-manage');
    await tap(tester, find.text('จัดส่ง'));
    await waitFor(tester, find.byKey(const Key('latitude')));
    await shot(binding, tester, 'store-7-delivery-settings');
  });
}
