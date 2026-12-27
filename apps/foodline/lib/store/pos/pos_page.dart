/// Point of sale: sell, unpaid bills, receipts, the cash drawer and the printer.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:foodline_core/foodline_core.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../admin/counter_order.dart';
import '../admin/kit.dart';
import '../features/bills_page.dart';
import 'receipt.dart';

class PosPage extends StatelessWidget {
  const PosPage({super.key, required this.shopId});
  final int shopId;

  @override
  Widget build(BuildContext context) {
    Widget tile(IconData icon, String title, String subtitle, Widget Function() page) => Card(
      child: ListTile(leading: Icon(icon, size: 32), title: Text(title), subtitle: Text(subtitle), trailing: const Icon(Icons.chevron_right), onTap: () => openPage<void>(context, page())),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('POS ขายหน้าร้าน')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          tile(Icons.point_of_sale, 'ขาย', 'เลือกเมนู รับเงิน หรือส่งครัวไว้จ่ายทีหลัง', () => CounterOrderPage(shopId: shopId)),
          tile(Icons.table_restaurant, 'บิลค้าง', 'รับเงิน แยกบิล ย้ายหรือรวมโต๊ะ', () => BillsPage(shopId: shopId)),
          tile(Icons.receipt_long, 'ใบเสร็จ', 'ค้นหาและพิมพ์ซ้ำ', () => ReceiptsPage(shopId: shopId)),
          tile(Icons.savings, 'กะเงินสด', 'เปิดกะ เงินเข้าออก นับเงินปิดกะ', () => ShiftPage(shopId: shopId)),
          tile(Icons.print, 'ตั้งค่า', 'พร้อมเพย์ หัวท้ายใบเสร็จ เครื่องพิมพ์', () => PosSettingsPage(shopId: shopId)),
        ],
      ),
    );
  }
}

class ReceiptsPage extends StatelessWidget {
  const ReceiptsPage({super.key, required this.shopId});
  final int shopId;

  Future<void> _reprint(BuildContext context, Json receipt) async {
    try {
      final shop = asJson(await apiOf(context).get('/api/pos/settings', query: {'storeId': shopId}));
      await printReceipt(receipt, shop, await PrinterSetup.load());
    } on ApiException catch (e) {
      if (context.mounted) showMessage(context, e.message);
    } on PrintFailure catch (e) {
      if (context.mounted) showMessage(context, e.message);
    } catch (e) {
      if (context.mounted) showMessage(context, 'พิมพ์ไม่สำเร็จ: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PagedPage<Json>(
      title: 'ใบเสร็จ',
      empty: const MessageView(icon: Icons.receipt_long, message: 'ยังไม่มีใบเสร็จ'),
      load: (cursor, query) async {
        final rows = await getList(apiOf(context), '/api/pos/receipts', query: {'storeId': shopId, 'limit': 30, 'before': ?cursor});
        return (items: rows, next: rows.length == 30 ? rows.last['id'] : null);
      },
      matches: (r, q) => matchesSearch(q, ['#${r['number']}', 'โต๊ะ ${r['tableNumber']}', r['cashierName'], for (final l in asJsonList(r['lines'])) l['name']]),
      itemBuilder: (context, r, _) => Row2(
        title: '#${r['number']} · ${baht(asInt(r['total']))} · ${methodLabel(asString(r['method']))}',
        subtitle: '${thaiDate(r['createdAt'])} ${clock(asDate(r['createdAt']))} · ${asString(r['tableNumber']).isEmpty ? 'หน้าร้าน' : 'โต๊ะ ${r['tableNumber']}'} · ${r['cashierName']}',
        trailing: const Icon(Icons.print),
        onTap: () => _reprint(context, r),
      ),
    );
  }
}

class ShiftPage extends StatelessWidget {
  const ShiftPage({super.key, required this.shopId});
  final int shopId;

  Future<void> _form(BuildContext context, ListActions list, {required String title, required String path, required List<F> fields, Json extra = const {}}) async {
    if (await editForm(context, title: title, fields: fields, onSubmit: (v) async => apiOf(context).post(path, {...v, ...extra, 'storeId': shopId}))) list.reload();
  }

  @override
  Widget build(BuildContext context) {
    return DataPage<Json>(
      title: 'กะเงินสด',
      load: () async => asJson(await apiOf(context).get('/api/pos/shift', query: {'storeId': shopId})),
      children: (context, data, list) {
        final current = data['current'] == null ? null : asJson(data['current']);
        final theme = Theme.of(context);
        Widget money(String label, Object? value, {TextStyle? style}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 3),
          child: Row(
            children: [
              Expanded(child: Text(label, style: style)),
              Text(baht(asInt(value)), style: style),
            ],
          ),
        );
        Widget button(Widget child) => Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: child);
        String difference(int d) => d == 0 ? 'ตรง' : (d > 0 ? 'เกิน ${baht(d)}' : 'ขาด ${baht(-d)}');
        const amount = F('amount', 'จำนวนเงิน (บาท)', type: FType.integer, required: true);
        const reason = F('reason', 'เหตุผล', required: true);
        return [
          if (current == null)
            button(
              FilledButton.icon(
                icon: const Icon(Icons.lock_open),
                label: const Text('เปิดกะ'),
                onPressed: () => _form(
                  context,
                  list,
                  title: 'เปิดกะ',
                  path: '/api/pos/shift',
                  fields: const [F('openingFloat', 'เงินทอนตั้งต้นในลิ้นชัก (บาท)', type: FType.integer, required: true)],
                ),
              ),
            )
          else ...[
            SectionTitle('กะของ ${current['openedByName']} · เปิด ${clock(asDate(current['openedAt']))} · ${current['bills']} บิล'),
            money('เงินตั้งต้น', current['openingFloat']),
            money('ขายเงินสด', current['cash']),
            money('พร้อมเพย์', current['qr']),
            money('โอน', current['transfer']),
            money('นำเงินเข้า', current['moneyIn']),
            money('นำเงินออก', current['moneyOut']),
            money('เงินสดที่ควรมีในลิ้นชัก', current['expectedCash'], style: theme.textTheme.titleLarge),
            button(
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _form(context, list, title: 'นำเงินเข้าลิ้นชัก', path: '/api/pos/shift/move', fields: const [amount, reason], extra: {'kind': 'in'}),
                      child: const Text('นำเงินเข้า'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _form(context, list, title: 'นำเงินออกจากลิ้นชัก', path: '/api/pos/shift/move', fields: const [amount, reason], extra: {'kind': 'out'}),
                      child: const Text('นำเงินออก'),
                    ),
                  ),
                ],
              ),
            ),
            button(
              FilledButton.icon(
                icon: const Icon(Icons.lock),
                label: const Text('นับเงินและปิดกะ'),
                onPressed: () => _form(
                  context,
                  list,
                  title: 'ปิดกะ',
                  path: '/api/pos/shift/close',
                  fields: const [
                    F('countedCash', 'เงินสดที่นับได้จริง (บาท)', type: FType.integer, required: true),
                    F('note', 'หมายเหตุ'),
                  ],
                ),
              ),
            ),
          ],
          const SectionTitle('กะที่ปิดแล้ว'),
          for (final s in asJsonList(data['history']))
            Row2(
              title: '${thaiDate(s['openedAt'])} ${clock(asDate(s['openedAt']))} · ${s['openedByName']}',
              subtitle: 'ควรมี ${baht(asInt(s['expectedCash']))} · นับได้ ${baht(asInt(s['countedCash']))} · ${difference(asInt(s['countedCash']) - asInt(s['expectedCash']))}',
            ),
        ];
      },
    );
  }
}

class PosSettingsPage extends StatefulWidget {
  const PosSettingsPage({super.key, required this.shopId});
  final int shopId;

  @override
  State<PosSettingsPage> createState() => _PosSettingsPageState();
}

class _PosSettingsPageState extends State<PosSettingsPage> {
  PrinterSetup? _printer;
  Json _shop = const {};
  final _address = TextEditingController();

  @override
  void initState() {
    super.initState();
    PrinterSetup.load().then((p) {
      if (!mounted) return;
      _address.text = p.kind == PrinterKind.lan ? p.address : '';
      setState(() => _printer = p);
    });
    _loadShop();
  }

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _loadShop() async {
    try {
      final s = asJson(await apiOf(context).get('/api/pos/settings', query: {'storeId': widget.shopId}));
      if (mounted) setState(() => _shop = s);
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  Future<void> _editShop() async {
    final saved = await editForm(
      context,
      title: 'ใบเสร็จและพร้อมเพย์',
      initial: _shop,
      fields: const [
        F('promptPayId', 'พร้อมเพย์ (เบอร์โทร หรือเลขบัตร/ผู้เสียภาษี)'),
        F('receiptHeader', 'ข้อความหัวใบเสร็จ'),
        F('receiptFooter', 'ข้อความท้ายใบเสร็จ'),
        F('taxId', 'เลขประจำตัวผู้เสียภาษี'),
      ],
      onSubmit: (v) async => apiOf(context).put('/api/pos/settings', {...v.map((k, x) => MapEntry(k, x ?? '')), 'storeId': widget.shopId}),
    );
    if (saved) await _loadShop();
  }

  Future<void> _save(PrinterSetup p) async {
    setState(() => _printer = p);
    await p.save();
  }

  Future<void> _pickBluetooth() async {
    if (!await PrintBluetoothThermal.isPermissionBluetoothGranted) {
      if (mounted) showMessage(context, 'กรุณาอนุญาตให้แอปใช้บลูทูธ แล้วลองใหม่');
      return;
    }
    final devices = await PrintBluetoothThermal.pairedBluetooths;
    if (!mounted) return;
    if (devices.isEmpty) return showMessage(context, 'ยังไม่พบเครื่องพิมพ์ จับคู่ในการตั้งค่าบลูทูธของเครื่องก่อน');
    final mac = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [for (final d in devices) ListTile(leading: const Icon(Icons.print), title: Text(d.name), subtitle: Text(d.macAdress), onTap: () => Navigator.pop(c, d.macAdress))],
        ),
      ),
    );
    if (mac != null) await _save(_printer!.copyWith(address: mac));
  }

  Future<void> _test() async {
    final sample = <String, dynamic>{
      'number': 0,
      'createdAt': DateTime.now().toIso8601String(),
      'cashierName': 'ทดสอบ',
      'subtotal': 100,
      'discount': 0,
      'total': 100,
      'method': 'cash',
      'received': 100,
      'changeDue': 0,
      'lines': [
        {'name': 'ทดสอบพิมพ์ภาษาไทย', 'qty': 1, 'amount': 100, 'options': <String>[]},
      ],
    };
    try {
      await printReceipt(sample, _shop, _printer!);
    } on PrintFailure catch (e) {
      if (mounted) showMessage(context, e.message);
    } catch (e) {
      if (mounted) showMessage(context, 'พิมพ์ไม่สำเร็จ: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _printer;
    String shown(String key) => asString(_shop[key]).isEmpty ? 'ยังไม่ได้ตั้ง' : asString(_shop[key]);
    return Scaffold(
      appBar: AppBar(title: const Text('ตั้งค่า POS')),
      body: p == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                const SectionTitle('ร้าน (ใช้ร่วมกันทุกเครื่อง)'),
                Card(
                  child: ListTile(
                    title: Text('พร้อมเพย์: ${shown('promptPayId')}'),
                    subtitle: Text('หัวใบเสร็จ: ${shown('receiptHeader')}\nท้ายใบเสร็จ: ${shown('receiptFooter')}\nเลขผู้เสียภาษี: ${shown('taxId')}'),
                    trailing: asBool(_shop['canEdit']) ? const Icon(Icons.edit) : null,
                    onTap: asBool(_shop['canEdit']) ? _editShop : null,
                  ),
                ),
                const SectionTitle('เครื่องพิมพ์ (เฉพาะเครื่องนี้)'),
                RadioGroup<PrinterKind>(
                  groupValue: p.kind,
                  onChanged: (k) {
                    if (k != null) _save(p.copyWith(kind: k, address: k == PrinterKind.lan ? _address.text.trim() : ''));
                  },
                  child: const Column(
                    children: [
                      RadioListTile(value: PrinterKind.none, title: Text('ยังไม่ใช้เครื่องพิมพ์')),
                      RadioListTile(value: PrinterKind.system, title: Text('เครื่องพิมพ์ของมือถือ/แท็บเล็ต'), subtitle: Text('Wi-Fi, AirPrint หรือบันทึกเป็น PDF')),
                      RadioListTile(value: PrinterKind.bluetooth, title: Text('เครื่องพิมพ์ความร้อน บลูทูธ')),
                      RadioListTile(value: PrinterKind.lan, title: Text('เครื่องพิมพ์ความร้อน LAN / Wi-Fi (พอร์ต 9100)')),
                    ],
                  ),
                ),
                if (p.kind == PrinterKind.lan)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: _address,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                      decoration: const InputDecoration(labelText: 'IP ของเครื่องพิมพ์ เช่น 192.168.1.50'),
                      onChanged: (v) => _save(p.copyWith(address: v.trim())),
                    ),
                  ),
                if (p.kind == PrinterKind.bluetooth)
                  Card(
                    child: ListTile(
                      title: const Text('เลือกเครื่องพิมพ์ที่จับคู่ไว้'),
                      subtitle: Text(p.address.isEmpty ? 'ยังไม่ได้เลือก' : p.address),
                      trailing: const Icon(Icons.bluetooth),
                      onTap: _pickBluetooth,
                    ),
                  ),
                if (p.kind != PrinterKind.none) ...[
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: SegmentedButton<int>(
                      segments: const [
                        ButtonSegment(value: 58, label: Text('กระดาษ 58 มม.')),
                        ButtonSegment(value: 80, label: Text('กระดาษ 80 มม.')),
                      ],
                      selected: {p.paper},
                      onSelectionChanged: (s) => _save(p.copyWith(paper: s.first)),
                    ),
                  ),
                  SwitchListTile(
                    title: const Text('พิมพ์ใบเสร็จอัตโนมัติหลังรับเงิน'),
                    value: p.auto,
                    onChanged: (on) => _save(p.copyWith(auto: on)),
                  ),
                  SwitchListTile(
                    title: const Text('พิมพ์ใบครัวอัตโนมัติเมื่อรับออเดอร์'),
                    value: p.kitchen,
                    onChanged: (on) => _save(p.copyWith(kitchen: on)),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: OutlinedButton.icon(onPressed: _test, icon: const Icon(Icons.print), label: const Text('พิมพ์ทดสอบ')),
                  ),
                ],
              ],
            ),
    );
  }
}
