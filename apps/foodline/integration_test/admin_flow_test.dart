// Opens every back-office screen against a real (local) backend and saves real records through the forms.
// Needs a super admin account. Run like store_flow_test.dart.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodline_core/foodline_core.dart';
import 'package:integration_test/integration_test.dart';
import 'package:foodline/main.dart' as app;

import 'support.dart';

const email = String.fromEnvironment('TEST_EMAIL');
const password = String.fromEnvironment('TEST_PASSWORD');

const pages = [
  'สร้างออเดอร์หน้าร้าน', 'โต๊ะและ QR', 'ประวัติงานจัดส่ง', 'รีวิวจากลูกค้า', 'โปรโมชั่น', 'คูปอง', 'สมาชิกและแต้ม', 'Broadcast', 'วิเคราะห์ลูกค้า',
  'รายชื่อพนักงาน', 'บันทึกเวลาและอนุมัติ', 'สรุปเวลารายเดือน', 'กะทำงาน', 'วันลา', 'ประเมินผลงาน', 'สต๊อกวัตถุดิบ', 'การเงินและรายงาน',
  'ใบสมัครใหม่', 'ไรเดอร์', 'โซนจัดส่ง', 'ผู้ใช้งานระบบ', 'บันทึกการใช้งาน',
];

class _Problems {
  final all = <String>[];
  void add(String text) {
    debugPrint('PROBLEM $text');
    all.add(text);
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('every back-office screen loads and saves', (tester) async {
    final problems = _Problems();
    await app.main();
    await waitFor(tester, find.byWidgetPredicate((w) => w.key == const Key('email') || w is NavigationBar || w is BrandMark));
    if (find.text('เลือกวิธีใช้งานของคุณ').evaluate().isNotEmpty) await tap(tester, find.text('ร้านค้า'));
    await waitFor(tester, find.byWidgetPredicate((w) => w.key == const Key('email') || w is NavigationBar));
    if (find.byKey(const Key('email')).evaluate().isNotEmpty) {
      await tester.enterText(find.byKey(const Key('email')), email);
      await tester.enterText(find.byKey(const Key('password')), password);
      await tap(tester, find.text('เข้าสู่ระบบ'));
    }
    await tap(tester, find.widgetWithText(NavigationDestination, 'จัดการ'));

    Future<void> wait([int ms = 1800]) async {
      for (var i = 0; i < ms ~/ 100; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    List<String> visible() => [for (final t in tester.widgetList<Text>(find.byType(Text))) if (t.data != null) t.data!];

    Future<void> settled() async {
      for (var i = 0; i < 90 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty; i++) {
        await wait(500);
      }
    }

    Future<void> open(String title) async {
      final tile = find.widgetWithText(InkWell, title);
      tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
      await wait(300);
      debugPrint('STEP $title');
      await tester.scrollUntilVisible(tile, 250, scrollable: find.byType(Scrollable).first, maxScrolls: 60);
      await tester.ensureVisible(tile);
      await wait(400);
      await tester.tap(tile);
      await wait();
      await settled();
    }

    Future<void> back() async {
      await tester.pageBack();
      await wait(700);
    }

    void check(String where) {
      final error = tester.takeException();
      if (error != null) problems.add('$where: $error');
      if (find.byType(MessageView).evaluate().isNotEmpty) problems.add('$where: ${visible().join(' | ')}');
      if (find.byType(CircularProgressIndicator).evaluate().isNotEmpty) problems.add('$where: still loading');
      final bar = find.descendant(of: find.byType(SnackBar), matching: find.byType(Text));
      if (bar.evaluate().isNotEmpty) problems.add('$where: ${tester.widget<Text>(bar.first).data}');
    }

    for (var i = 0; i < pages.length; i++) {
      await open(pages[i]);
      check(pages[i]);
      await shot(binding, tester, 'admin-${i + 1}');
      await back();
    }

    Future<void> type(String key, String value) async {
      final field = find.byKey(Key(key));
      await tester.ensureVisible(field.first);
      await tester.enterText(field.first, value);
      await wait(200);
    }

    Future<void> choose(String key, String option) async {
      final field = find.byKey(Key(key));
      await tester.ensureVisible(field.first);
      await tester.tap(field.first);
      await wait(600);
      await tester.tap(find.text(option).last);
      await wait(600);
    }

    Future<void> pickDay(String label) async {
      final field = find.widgetWithText(ListTile, label);
      await tester.ensureVisible(field);
      await tester.tap(field);
      await wait(700);
      await tester.tap(find.text(MaterialLocalizations.of(tester.element(find.byType(DatePickerDialog))).okButtonLabel));
      await wait(600);
    }

    /// Saves the open form; a form that stays open did not save.
    Future<void> save(String where, {String label = 'บันทึก', String? expect}) async {
      FocusManager.instance.primaryFocus?.unfocus();
      await wait(500);
      await tester.tap(find.widgetWithText(FilledButton, label));
      for (var i = 0; i < 90 && find.widgetWithText(FilledButton, label).evaluate().isNotEmpty && find.byType(SnackBar).evaluate().isEmpty; i++) {
        await wait(500);
      }
      await wait(1500);
      await settled();
      if (find.widgetWithText(FilledButton, label).evaluate().isNotEmpty) {
        final bar = find.descendant(of: find.byType(SnackBar), matching: find.byType(Text));
        problems.add('$where did not save: ${bar.evaluate().isEmpty ? visible().join(' | ') : tester.widget<Text>(bar.first).data}');
        await back();
      } else if (expect != null && find.textContaining(expect).evaluate().isEmpty) {
        problems.add('$where: saved but "$expect" is not listed: ${visible().join(' | ')}');
      }
    }

    Future<void> create(String page, String button, Future<void> Function() fill, {String? expect}) async {
      await open(page);
      await tester.tap(find.widgetWithText(FloatingActionButton, button));
      await wait(900);
      try {
        await fill();
        await save(page, expect: expect);
      } catch (e) {
        problems.add('$page: $e');
        await back();
      }
      check(page);
      await back();
    }

    final run = DateTime.now().millisecondsSinceEpoch % 100000;
    await create('โต๊ะและ QR', 'เพิ่มโต๊ะ', () => type('name', 'T$run'), expect: 'โต๊ะ T$run');
    await open('โต๊ะและ QR');
    await tester.tap(find.byTooltip('ค้นหา'));
    await wait(600);
    await type('search', 'zzzz');
    await wait(600);
    if (find.text('ไม่พบที่ค้นหา').evaluate().isEmpty) problems.add('search: nonsense still lists rows');
    await type('search', 'T$run');
    await wait(600);
    if (find.text('โต๊ะ T$run').evaluate().isEmpty) problems.add('search: the new table was not found');
    await shot(binding, tester, 'admin-search');
    await back();
    await create('คูปอง', 'สร้างคูปอง', () async {
      await type('code', 'APP$run');
      await type('value', '20');
    }, expect: 'APP$run');
    await create('โปรโมชั่น', 'สร้างโปร', () async {
      await type('name', 'ลด10-$run');
      await type('percent', '10');
    }, expect: 'ลด10-$run');
    await create('รายชื่อพนักงาน', 'เพิ่มพนักงาน', () async {
      await type('displayName', 'พนักงาน$run');
      await type('pin', '${10000 + run % 80000}');
    }, expect: 'พนักงาน$run');
    await create('กะทำงาน', 'เพิ่มกะ', () async {
      await choose('employeeId', 'พนักงาน$run');
      await pickDay('วันที่');
      for (final label in ['เริ่มงาน', 'เลิกงาน']) {
        await tester.tap(find.widgetWithText(ListTile, label));
        await wait(700);
        await tester.tap(find.text(MaterialLocalizations.of(tester.element(find.byType(TimePickerDialog))).okButtonLabel));
        await wait(600);
      }
    }, expect: 'พนักงาน$run');
    await create('วันลา', 'บันทึกวันลา', () async {
      await choose('employeeId', 'พนักงาน$run');
      await pickDay('ตั้งแต่');
      await pickDay('ถึง');
    }, expect: 'พนักงาน$run');
    await open('ประเมินผลงาน');
    await tester.tap(find.text('พนักงาน$run'));
    await wait();
    await settled();
    await tester.tap(find.widgetWithText(FloatingActionButton, 'ประเมิน'));
    await wait(900);
    for (final key in ['punctualityScore', 'qualityScore', 'responsibilityScore', 'teamworkScore', 'attitudeScore']) {
      await choose(key, '4');
    }
    await save('evaluation', expect: 'เฉลี่ย 4.0');
    check('evaluation');
    await back();
    await back();
    await create('สต๊อกวัตถุดิบ', 'เพิ่มรายการ', () async {
      await type('name', 'ข้าวสาร$run');
      await type('unit', 'กก.');
      await type('minStock', '5');
    }, expect: 'ข้าวสาร$run');
    await create('โซนจัดส่ง', 'เพิ่มโซน', () async {
      await type('name', 'โซน$run');
      await type('baseFee', '30');
    }, expect: 'โซน$run');
    await create('ผู้ใช้งานระบบ', 'เพิ่มผู้ใช้', () async {
      await type('email', 'u$run@foodline.test');
      await type('password', 'secret123');
      await tester.ensureVisible(find.widgetWithText(FilterChip, 'ครัวตัวอย่าง'));
      await tester.tap(find.widgetWithText(FilterChip, 'ครัวตัวอย่าง'));
    }, expect: 'u$run@foodline.test');
    // Stock movement on the item just made.
    await open('สต๊อกวัตถุดิบ');
    await tester.tap(find.text('ข้าวสาร$run'));
    await wait(900);
    await type('quantity', '12');
    await save('stock movement', expect: 'คงเหลือ 12');
    check('stock movement');
    await back();

    // Loyalty: switch it on, add a tier and a reward.
    await open('สมาชิกและแต้ม');
    await tester.tap(find.text('ตั้งค่าระบบแต้ม'));
    await wait(900);
    await tester.tap(find.widgetWithText(SwitchListTile, 'เปิดระบบสมาชิก'));
    await save('loyalty settings');
    await tester.tap(find.widgetWithText(TextButton, 'เพิ่มระดับ'));
    await wait(900);
    await type('name', 'ทอง$run');
    await save('tier', expect: 'ทอง$run');
    await tester.tap(find.text('ของรางวัลแลกแต้ม'));
    await wait();
    await tester.tap(find.widgetWithText(FloatingActionButton, 'เพิ่มรางวัล'));
    await wait(900);
    await type('name', 'ส่วนลด$run');
    await type('pointsCost', '100');
    await type('amount', '20');
    await save('reward', expect: 'ส่วนลด$run');
    check('loyalty');
    await back();
    await back();

    // Finance: set up the books, then record and list an expense.
    await open('การเงินและรายงาน');
    if (find.widgetWithText(FilledButton, 'เริ่มต้นใช้งาน').evaluate().isNotEmpty) {
      await tester.tap(find.widgetWithText(FilledButton, 'เริ่มต้นใช้งาน'));
      await wait(3000);
      await settled();
      await wait(1500);
    }
    check('finance setup');
    await tester.tap(find.widgetWithText(FloatingActionButton, 'บันทึกรายการ'));
    await wait(900);
    await type('amount', '150.50');
    await tester.ensureVisible(find.byKey(const Key('accountId')).first);
    await tester.tap(find.byKey(const Key('accountId')).first);
    await wait(600);
    await tester.tap(find.textContaining('เงินสด').last);
    await wait(600);
    await tester.ensureVisible(find.byKey(const Key('categoryId')).first);
    await tester.tap(find.byKey(const Key('categoryId')).first);
    await wait(600);
    await tester.tap(find.textContaining('จ่าย ·').first);
    await wait(600);
    await type('description', 'ค่าแก๊ส$run');
    await save('finance entry');
    await tester.scrollUntilVisible(find.textContaining('ค่าแก๊ส$run'), 300, scrollable: find.byType(Scrollable).first);
    await shot(binding, tester, 'admin-finance');
    check('finance entry');
    await back();

    // Counter order: put a dish in the basket and send it to the kitchen.
    await open('สร้างออเดอร์หน้าร้าน');
    await tester.tap(find.text('ข้าวกะเพราหมูสับ'));
    await wait(900);
    await tester.tap(find.textContaining('ต่อไป'));
    await wait(900);
    await save('counter order', label: 'ส่งเข้าครัว');
    await back();

    expect(problems.all, isEmpty, reason: problems.all.join('\n'));
  });
}
