import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodline/store/pos/receipt.dart';

void main() {
  test('a printer picture is one bit per dot, in bands, then cut', () {
    // 10 dots wide, 130 high: two bands. White, except the very first dot.
    const width = 10, height = 130;
    final rgba = Uint8List(width * height * 4)..fillRange(0, width * height * 4, 255);
    rgba.setRange(0, 3, [0, 0, 0]);
    final bytes = escPos(rgba, width, height);
    expect(bytes.sublist(0, 2), [0x1B, 0x40]);
    expect(bytes.sublist(2, 10), [0x1D, 0x76, 0x30, 0x00, 2, 0, 128, 0]);
    expect(bytes.sublist(10, 12), [0x80, 0x00]);
    expect(bytes.sublist(10 + 2 * 128, 10 + 2 * 128 + 8), [0x1D, 0x76, 0x30, 0x00, 2, 0, 2, 0]);
    expect(bytes.sublist(bytes.length - 4), [0x1D, 0x56, 0x42, 0x00]);
  });

  testWidgets('the receipt is drawn at the width of the paper', (tester) async {
    await tester.runAsync(() async {
      final receipt = {'number': 3, 'total': 60, 'method': 'cash', 'received': 100, 'changeDue': 40, 'cashierName': 'ก', 'lines': [{'name': 'ข้าวผัด', 'qty': 1, 'amount': 60, 'options': <String>[]}]};
      final narrow = await drawReceipt(receipt, {'storeName': 'ครัว'}, paper: 58);
      final wide = await drawReceipt(receipt, {'storeName': 'ครัว'}, paper: 80);
      expect([narrow.width, wide.width], [384, 576]);
      expect(narrow.height, greaterThan(150));
    });
  });
}
