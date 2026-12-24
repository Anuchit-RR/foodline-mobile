import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:foodline_core/foodline_core.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../admin/kit.dart';
import 'receipt.dart';

/// Takes the money for a bill or a counter order, then shows the change and prints.
/// Pops true when the money was recorded.
class PayPage extends StatefulWidget {
  const PayPage({super.key, required this.shopId, required this.total, this.billId, this.orderId}) : assert(billId != null || orderId != null);
  final int shopId;
  final int total;
  final int? billId;
  final int? orderId;

  @override
  State<PayPage> createState() => _PayPageState();
}

class _PayPageState extends State<PayPage> {
  final _received = TextEditingController();
  final _discount = TextEditingController();
  final _reason = TextEditingController();
  String _method = 'cash';
  Json _settings = const {};
  String? _qr;
  int? _qrAmount;
  Json? _receipt;
  bool _busy = false;

  int get _off => int.tryParse(_discount.text) ?? 0;
  int get _due => (widget.total - _off).clamp(0, widget.total);
  int get _got => int.tryParse(_received.text) ?? _due;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _received.dispose();
    _discount.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    try {
      final s = asJson(await apiOf(context).get('/api/pos/settings', query: {'storeId': widget.shopId}));
      if (mounted) setState(() => _settings = s);
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  Future<void> _loadQr() async {
    final amount = _due;
    if (_method != 'qr' || amount <= 0 || amount == _qrAmount) return;
    _qrAmount = amount;
    try {
      final d = asJson(await apiOf(context).get('/api/pos/checkout', query: {'storeId': widget.shopId, 'amount': amount}));
      if (mounted && amount == _due) setState(() => _qr = asStringOrNull(d['payload']));
    } on ApiException catch (e) {
      _qrAmount = null;
      if (mounted) showMessage(context, e.message);
    }
  }

  Future<void> _pay() async {
    setState(() => _busy = true);
    try {
      final r = asJson(
        await apiOf(context).post('/api/pos/checkout', {
          'storeId': widget.shopId,
          if (widget.billId != null) 'sessionId': widget.billId else 'orderId': widget.orderId,
          'method': _method,
          if (_method == 'cash') 'received': _got,
          if (_off > 0) ...{'discount': _off, 'discountReason': _reason.text.trim()},
        }),
      );
      if (!mounted) return;
      setState(() => _receipt = r);
      final setup = await PrinterSetup.load();
      if (setup.auto && setup.kind != PrinterKind.none) await _print(setup);
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _print([PrinterSetup? setup]) async {
    try {
      await printReceipt(_receipt!, _settings, setup ?? await PrinterSetup.load());
    } on PrintFailure catch (e) {
      if (mounted) showMessage(context, e.message);
    } catch (e) {
      if (mounted) showMessage(context, 'พิมพ์ไม่สำเร็จ: $e');
    }
  }

  Widget _number(TextEditingController c, String label) => TextField(
    controller: c,
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    decoration: InputDecoration(labelText: label),
    onChanged: (_) => setState(() {}),
  );

  Widget _done(BuildContext context, Json r) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Icon(Icons.check_circle, size: 72, color: theme.colorScheme.primary),
        const SizedBox(height: 8),
        Text('ใบเสร็จ #${r['number']} · ${baht(asInt(r['total']))}', textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
        const SizedBox(height: 24),
        const Text('เงินทอน', textAlign: TextAlign.center),
        Text(baht(asInt(r['changeDue'])), textAlign: TextAlign.center, style: theme.textTheme.displayMedium),
        const SizedBox(height: 24),
        OutlinedButton.icon(onPressed: _print, icon: const Icon(Icons.print), label: const Text('พิมพ์ใบเสร็จ')),
        const SizedBox(height: 10),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('ขายต่อ')),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final receipt = _receipt;
    _loadQr();
    final change = _got - _due;
    final quick = {_due, (_due / 20).ceil() * 20, (_due / 100).ceil() * 100, 500, 1000}.where((v) => v >= _due);
    final ready = !_busy && _due > 0 && (_method != 'cash' || change >= 0) && (_off == 0 || _reason.text.trim().isNotEmpty);
    return PopScope(
      canPop: receipt == null && !_busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && receipt != null) Navigator.pop(context, true);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(receipt == null ? 'รับเงิน' : 'รับเงินแล้ว')),
        body: receipt != null
            ? _done(context, receipt)
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(baht(_due), textAlign: TextAlign.center, style: theme.textTheme.displayMedium),
                  const SizedBox(height: 16),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'cash', label: Text('เงินสด'), icon: Icon(Icons.payments)),
                      ButtonSegment(value: 'qr', label: Text('พร้อมเพย์'), icon: Icon(Icons.qr_code)),
                      ButtonSegment(value: 'transfer', label: Text('โอน'), icon: Icon(Icons.account_balance)),
                    ],
                    selected: {_method},
                    onSelectionChanged: (s) => setState(() => _method = s.first),
                  ),
                  const SizedBox(height: 16),
                  if (_method == 'cash') ...[
                    _number(_received, 'รับเงินมา'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [for (final v in quick) ActionChip(label: Text(v == _due ? 'พอดี' : baht(v)), onPressed: () => setState(() => _received.text = '$v'))],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      change < 0 ? 'ยังขาด ${baht(-change)}' : 'ทอน ${baht(change)}',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(color: change < 0 ? theme.colorScheme.error : theme.colorScheme.primary),
                    ),
                  ],
                  if (_method == 'qr') ...[
                    if (_qr != null) ...[
                      Center(
                        child: Container(
                          color: Colors.white,
                          padding: const EdgeInsets.all(12),
                          child: QrImageView(data: _qr!, size: 240),
                        ),
                      ),
                      const Text('ให้ลูกค้าสแกน แล้วตรวจยอดเข้าในแอปธนาคารก่อนกดยืนยัน', textAlign: TextAlign.center),
                    ] else
                      const Text('ยังไม่ได้ตั้งเบอร์พร้อมเพย์ของร้าน (POS → ตั้งค่า)', textAlign: TextAlign.center),
                  ],
                  if (_method == 'transfer') const Text('ตรวจยอดเงินเข้าบัญชีก่อนกดยืนยัน', textAlign: TextAlign.center),
                  if (asBool(_settings['canEdit'])) ...[
                    const SizedBox(height: 16),
                    _number(_discount, 'ส่วนลด (บาท)'),
                    if (_off > 0) ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: _reason,
                        decoration: const InputDecoration(labelText: 'เหตุผลของส่วนลด'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ],
                ],
              ),
        bottomNavigationBar: receipt != null
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: FilledButton(onPressed: ready ? _pay : null, child: Text(_busy ? 'กำลังบันทึก…' : 'ยืนยันรับเงิน ${baht(_due)}')),
                ),
              ),
      ),
    );
  }
}
