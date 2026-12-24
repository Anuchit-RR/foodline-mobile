import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodline/root.dart';
import 'package:foodline_core/foodline_core.dart';

void main() {
  testWidgets('one app: pick shop or rider, and go back to the choice', (tester) async {
    final store = ApiClient(baseUrl: 'https://x.test', tokens: MemoryTokenStore());
    final rider = ApiClient(baseUrl: 'https://x.test', tokens: MemoryTokenStore());
    final role = MemoryTokenStore();
    final push = PushService(api: store, app: 'store');
    await tester.pumpWidget(FoodlineRoot(storeApi: store, riderApi: rider, push: push, roleStore: role, prefs: MemoryTokenStore()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('ไรเดอร์'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('phone')), findsOneWidget);
    expect(await role.read(), 'rider');
    expect(push.app, 'rider');

    await tester.tap(find.textContaining('เปลี่ยนผู้ใช้งาน'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ร้านค้า'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('email')), findsOneWidget);
    expect(push.app, 'store');
  });
}
