// Drives the real app against a real (local) backend where an online rider has one job offer waiting.
//   flutter drive --driver=test_driver/integration_test.dart --target=integration_test/rider_flow_test.dart \
//     --dart-define=API_BASE_URL=http://127.0.0.1:3100 --dart-define=TEST_PHONE=... --dart-define=TEST_PASSWORD=...
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodline_core/foodline_core.dart';
import 'package:integration_test/integration_test.dart';
import 'package:foodline/main.dart' as app;

import 'support.dart';

const phone = String.fromEnvironment('TEST_PHONE');
const password = String.fromEnvironment('TEST_PASSWORD');

Future<void> swipe(WidgetTester tester, String label) async {
  await waitFor(tester, find.text(label));
  final handle = find.byIcon(Icons.keyboard_double_arrow_right);
  await tester.ensureVisible(handle.first);
  await tester.drag(handle.first, const Offset(600, 0));
  await tester.pump(const Duration(milliseconds: 800));
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('take the offered job and deliver it', (tester) async {
    await app.main();
    await waitFor(tester, find.byWidgetPredicate((w) => w.key == const Key('phone') || w is NavigationBar || w is BrandMark));
    if (find.text('เลือกวิธีใช้งานของคุณ').evaluate().isNotEmpty) await tap(tester, find.text('ไรเดอร์'));
    await waitFor(tester, find.byWidgetPredicate((w) => w.key == const Key('phone') || w is NavigationBar));
    if (find.byKey(const Key('phone')).evaluate().isNotEmpty) {
      await shot(binding, tester, 'rider-1-login');
      await tester.enterText(find.byKey(const Key('phone')), phone);
      await tester.enterText(find.byKey(const Key('password')), password);
      await tap(tester, find.text('เข้าสู่ระบบ'));
    }
    await waitFor(tester, find.text('เลื่อนเพื่อรับงาน'));
    await shot(binding, tester, 'rider-2-offer');
    await swipe(tester, 'เลื่อนเพื่อรับงาน');
    await waitFor(tester, find.text('ไปรับอาหารที่ร้าน'));
    await shot(binding, tester, 'rider-3-to-shop');
    await swipe(tester, 'เลื่อนเมื่อถึงร้านแล้ว');
    await waitFor(tester, find.text('ตรวจอาหารแล้วรับของ'));
    final boxes = find.byType(CheckboxListTile);
    for (var i = 0; i < boxes.evaluate().length; i++) {
      await tester.ensureVisible(boxes.at(i));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(boxes.at(i));
      await tester.pump(const Duration(milliseconds: 300));
    }
    await shot(binding, tester, 'rider-4-checklist');
    await swipe(tester, 'เลื่อนเมื่อรับอาหารแล้ว');
    await waitFor(tester, find.text('ไปส่งลูกค้า'));
    await shot(binding, tester, 'rider-5-to-customer');
    await swipe(tester, 'เลื่อนเมื่อส่งสำเร็จ');
    await waitFor(tester, find.textContaining('ยังไม่มีงานใหม่'));
    await tap(tester, find.text('รายได้'));
    await waitFor(tester, find.text('7 วันล่าสุด'));
    await waitFor(tester, find.textContaining('ครัวตัวอย่าง'));
    await shot(binding, tester, 'rider-6-earnings');
  });
}
