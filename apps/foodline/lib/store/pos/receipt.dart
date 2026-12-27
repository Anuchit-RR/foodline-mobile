/// Receipts: one picture, drawn here (so Thai comes out right on any printer), sent to whichever printer this phone uses.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:foodline_core/foodline_core.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:printing/printing.dart';

enum PrinterKind { none, system, bluetooth, lan }

/// Which printer this phone or tablet uses. Kept on the device, not on the server.
class PrinterSetup {
  const PrinterSetup({this.kind = PrinterKind.none, this.paper = 80, this.address = '', this.auto = true, this.kitchen = false});
  final PrinterKind kind;
  final int paper;

  /// IP address for LAN, MAC address (iOS: device id) for Bluetooth.
  final String address;
  final bool auto;

  /// Print a kitchen ticket by itself when an order is accepted or keyed in.
  final bool kitchen;

  static const _store = FlutterSecureStorage();

  static Future<PrinterSetup> load() async {
    try {
      final j = asJson(jsonDecode(await _store.read(key: 'pos.printer') ?? '{}'));
      return PrinterSetup(
        kind: PrinterKind.values.asNameMap()[j['kind']] ?? PrinterKind.none,
        paper: asInt(j['paper'], 80),
        address: asString(j['address']),
        auto: asBool(j['auto'], true),
        kitchen: asBool(j['kitchen']),
      );
    } catch (_) {
      return const PrinterSetup();
    }
  }

  Future<void> save() => _store.write(key: 'pos.printer', value: jsonEncode({'kind': kind.name, 'paper': paper, 'address': address, 'auto': auto, 'kitchen': kitchen}));

  PrinterSetup copyWith({PrinterKind? kind, int? paper, String? address, bool? auto, bool? kitchen}) =>
      PrinterSetup(kind: kind ?? this.kind, paper: paper ?? this.paper, address: address ?? this.address, auto: auto ?? this.auto, kitchen: kitchen ?? this.kitchen);
}

String methodLabel(String m) => switch (m) {
  'cash' => 'เงินสด',
  'qr' => 'QR พร้อมเพย์',
  'transfer' => 'โอนเงิน',
  _ => m,
};

String _when(Object? iso) {
  final t = asDate(iso);
  if (t == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(t.day)}/${two(t.month)}/${t.year} ${two(t.hour)}:${two(t.minute)}';
}

/// Draws the receipt at the printer's own dot width (58 mm = 384 dots, 80 mm = 576).
Future<ui.Image> drawReceipt(Json receipt, Json shop, {required int paper}) async {
  final width = paper == 58 ? 384.0 : 576.0;
  final size = paper == 58 ? 22.0 : 26.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  var y = 8.0;

  TextPainter layout(String text, double max, {double scale = 1, bool bold = false, TextAlign align = TextAlign.left}) => TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(color: const Color(0xFF000000), fontSize: size * scale, height: 1.35, fontWeight: bold ? FontWeight.w700 : FontWeight.w400),
    ),
    textAlign: align,
    textDirection: TextDirection.ltr,
  )..layout(minWidth: align == TextAlign.left ? 0 : max, maxWidth: max);

  void center(String text, {double scale = 1, bool bold = false}) {
    final p = layout(text, width, scale: scale, bold: bold, align: TextAlign.center);
    p.paint(canvas, Offset(0, y));
    y += p.height;
  }

  void row(String left, String right, {double scale = 1, bool bold = false}) {
    final r = layout(right, width, scale: scale, bold: bold);
    final l = layout(left, width - r.width - 12, scale: scale, bold: bold);
    l.paint(canvas, Offset(0, y));
    r.paint(canvas, Offset(width - r.width, y));
    y += l.height > r.height ? l.height : r.height;
  }

  void rule() {
    y += 6;
    for (var x = 0.0; x < width; x += 14) {
      canvas.drawRect(Rect.fromLTWH(x, y, 8, 2), Paint()..color = const Color(0xFF000000));
    }
    y += 10;
  }

  center(asString(shop['storeName']), scale: 1.35, bold: true);
  for (final line in [shop['receiptHeader'], shop['address'], if (asString(shop['taxId']).isNotEmpty) 'เลขประจำตัวผู้เสียภาษี ${shop['taxId']}']) {
    if (asString(line).isNotEmpty) center(asString(line), scale: 0.9);
  }
  rule();
  final table = asString(receipt['tableNumber']);
  row('ใบเสร็จ #${receipt['number']}', _when(receipt['createdAt']), scale: 0.9);
  row(table.isEmpty ? 'หน้าร้าน' : 'โต๊ะ $table', 'โดย ${receipt['cashierName']}', scale: 0.9);
  rule();
  for (final l in asJsonList(receipt['lines'])) {
    row('${l['qty']} × ${l['name']}', baht(asInt(l['amount'])));
    final options = (l['options'] as List?) ?? const [];
    if (options.isNotEmpty) row('    ${options.join(', ')}', '', scale: 0.85);
  }
  rule();
  if (asInt(receipt['discount']) > 0) {
    row('รวม', baht(asInt(receipt['subtotal'])));
    final why = asString(receipt['discountReason']);
    row(why.isEmpty ? 'ส่วนลด' : 'ส่วนลด ($why)', '-${baht(asInt(receipt['discount']))}');
  }
  row('สุทธิ', baht(asInt(receipt['total'])), scale: 1.3, bold: true);
  row(methodLabel(asString(receipt['method'])), baht(asInt(receipt['received'])));
  if (receipt['method'] == 'cash') row('เงินทอน', baht(asInt(receipt['changeDue'])));
  if (asString(shop['receiptFooter']).isNotEmpty) {
    rule();
    center(asString(shop['receiptFooter']));
  }
  y += 16;

  // White behind everything that was drawn.
  canvas.drawPaint(
    Paint()
      ..color = const Color(0xFFFFFFFF)
      ..blendMode = BlendMode.dstOver,
  );
  return recorder.endRecording().toImage(width.toInt(), y.ceil());
}

/// What the kitchen needs: big quantities and dish names, choices and notes, no prices.
Future<ui.Image> drawKitchenTicket({required String title, required List<({int qty, String name, List<String> options, String? remark})> lines, String? remark, required int paper}) async {
  final width = paper == 58 ? 384.0 : 576.0;
  final size = paper == 58 ? 26.0 : 32.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  var y = 8.0;
  void text(String value, {double scale = 1, bool bold = false}) {
    final p = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(color: const Color(0xFF000000), fontSize: size * scale, height: 1.35, fontWeight: bold ? FontWeight.w700 : FontWeight.w400),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: width);
    p.paint(canvas, Offset(0, y));
    y += p.height;
  }

  void rule() {
    y += 6;
    canvas.drawRect(Rect.fromLTWH(0, y, width, 3), Paint()..color = const Color(0xFF000000));
    y += 10;
  }

  text(title, scale: 1.3, bold: true);
  text(_when(DateTime.now().toIso8601String()), scale: 0.75);
  rule();
  for (final l in lines) {
    text('${l.qty} × ${l.name}', scale: 1.1, bold: true);
    if (l.options.isNotEmpty) text('   + ${l.options.join(', ')}', scale: 0.9);
    if ((l.remark ?? '').isNotEmpty) text('   ** ${l.remark}', bold: true);
    y += 6;
  }
  if ((remark ?? '').isNotEmpty) {
    rule();
    text('หมายเหตุ: $remark', bold: true);
  }
  y += 24;
  canvas.drawPaint(
    Paint()
      ..color = const Color(0xFFFFFFFF)
      ..blendMode = BlendMode.dstOver,
  );
  return recorder.endRecording().toImage(width.toInt(), y.ceil());
}

/// ESC/POS "print raster image" bytes: start, the picture in 1 bit per dot, feed, cut.
Uint8List escPos(Uint8List rgba, int width, int height) {
  final bytesPerRow = (width + 7) ~/ 8;
  final out = BytesBuilder()..add([0x1B, 0x40]);
  // Small bands keep cheap printers' buffers from overflowing.
  const band = 128;
  for (var top = 0; top < height; top += band) {
    final rows = height - top < band ? height - top : band;
    out.add([0x1D, 0x76, 0x30, 0x00, bytesPerRow & 0xFF, bytesPerRow >> 8, rows & 0xFF, rows >> 8]);
    final data = Uint8List(bytesPerRow * rows);
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < width; x++) {
        final i = ((top + y) * width + x) * 4;
        if (rgba[i] * 299 + rgba[i + 1] * 587 + rgba[i + 2] * 114 < 160000) data[y * bytesPerRow + (x >> 3)] |= 0x80 >> (x & 7);
      }
    }
    out.add(data);
  }
  out.add([0x0A, 0x0A, 0x0A, 0x1D, 0x56, 0x42, 0x00]);
  return out.takeBytes();
}

class PrintFailure implements Exception {
  const PrintFailure(this.message);
  final String message;
}

Future<void> printReceipt(Json receipt, Json shop, PrinterSetup setup) async {
  if (setup.kind == PrinterKind.none) throw const PrintFailure('ยังไม่ได้เลือกเครื่องพิมพ์ (POS → ตั้งค่า)');
  await printPicture(await drawReceipt(receipt, shop, paper: setup.paper), setup, name: 'receipt-${receipt['number']}');
}

/// Sends a drawn page to this phone's printer and lets go of the picture.
Future<void> printPicture(ui.Image image, PrinterSetup setup, {required String name}) async {
  if (setup.kind == PrinterKind.none) throw const PrintFailure('ยังไม่ได้เลือกเครื่องพิมพ์ (POS → ตั้งค่า)');
  final width = image.width;
  final height = image.height;

  if (setup.kind == PrinterKind.system) {
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    image.dispose();
    final paperWidth = setup.paper * PdfPageFormat.mm;
    final format = PdfPageFormat(paperWidth, (paperWidth - 4 * PdfPageFormat.mm) * height / width + 4 * PdfPageFormat.mm, marginAll: 2 * PdfPageFormat.mm);
    final doc = pw.Document()
      ..addPage(
        pw.Page(
          pageFormat: format,
          build: (_) => pw.Image(pw.MemoryImage(png), fit: pw.BoxFit.contain),
        ),
      );
    await Printing.layoutPdf(name: name, format: format, onLayout: (_) => doc.save());
    return;
  }

  final rgba = (await image.toByteData())!.buffer.asUint8List();
  image.dispose();
  final bytes = escPos(rgba, width, height);
  if (setup.address.isEmpty) throw const PrintFailure('ยังไม่ได้ระบุเครื่องพิมพ์ (POS → ตั้งค่า)');

  if (setup.kind == PrinterKind.lan) {
    Socket? socket;
    try {
      socket = await Socket.connect(setup.address, 9100, timeout: const Duration(seconds: 6));
      socket.add(bytes);
      await socket.flush();
    } on SocketException {
      throw PrintFailure('ติดต่อเครื่องพิมพ์ ${setup.address} ไม่ได้ ตรวจว่าเปิดอยู่และใช้ Wi-Fi วงเดียวกัน');
    } finally {
      await socket?.close();
    }
    return;
  }

  if (!await PrintBluetoothThermal.isPermissionBluetoothGranted) throw const PrintFailure('กรุณาอนุญาตให้แอปใช้บลูทูธ แล้วลองใหม่');
  if (!await PrintBluetoothThermal.bluetoothEnabled) throw const PrintFailure('กรุณาเปิดบลูทูธ');
  if (!await PrintBluetoothThermal.connectionStatus && !await PrintBluetoothThermal.connect(macPrinterAddress: setup.address)) {
    throw const PrintFailure('เชื่อมต่อเครื่องพิมพ์บลูทูธไม่ได้ ตรวจว่าเปิดเครื่องและจับคู่แล้ว');
  }
  final ok = await PrintBluetoothThermal.writeBytes(bytes);
  await PrintBluetoothThermal.disconnect;
  if (!ok) throw const PrintFailure('ส่งข้อมูลไปเครื่องพิมพ์ไม่สำเร็จ');
}
