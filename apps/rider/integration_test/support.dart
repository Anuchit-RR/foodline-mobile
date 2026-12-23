import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

bool _converted = false;

Future<void> shot(IntegrationTestWidgetsFlutterBinding binding, WidgetTester tester, String name) async {
  if (Platform.isAndroid && !_converted) {
    await binding.convertFlutterSurfaceToImage();
    _converted = true;
  }
  await tester.pump(const Duration(milliseconds: 400));
  await binding.takeScreenshot('${Platform.operatingSystem}-$name');
}

/// Polling screens never settle, so wait for a specific thing to appear instead.
Future<void> waitFor(WidgetTester tester, Finder finder, {int seconds = 40}) async {
  for (var i = 0; i < seconds * 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
    if (finder.evaluate().isNotEmpty) return;
  }
  final shown = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).toList();
  fail('did not appear: $finder\non screen: $shown');
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await waitFor(tester, finder);
  await tester.tap(finder.first);
  await tester.pump(const Duration(milliseconds: 600));
}
