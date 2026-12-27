import 'package:flutter/material.dart';
import 'package:foodline_core/foodline_core.dart';

import 'finance_tools.dart';
import 'kit.dart';

/// The finance API keeps money in satang.
String satang(Object? v) {
  final n = asInt(v);
  final text = baht(n.abs() ~/ 100);
  final rest = n.abs() % 100;
  return '${n < 0 ? '-' : ''}$text${rest == 0 ? '' : '.${rest.toString().padLeft(2, '0')}'}';
}

const _types = [('income', 'รายรับ'), ('expense', 'รายจ่าย'), ('transfer', 'โอนระหว่างบัญชี')];
const _accountTypes = [('cash', 'เงินสด'), ('bank', 'ธนาคาร'), ('ewallet', 'กระเป๋าเงิน'), ('other', 'อื่นๆ')];

class _Month {
  _Month(this.first);
  final DateTime first;
  String get from => isoDay(first);
  String get to => isoDay(DateTime(first.year, first.month + 1, 0));
  String get key => '${first.year}-${first.month.toString().padLeft(2, '0')}';
  _Month shift(int by) => _Month(DateTime(first.year, first.month + by));
}

/// The finance screen's rows: the month summary first, then each entry.
sealed class _Row {}

class _Head extends _Row {
  _Head(this.meta, this.overview);
  final Json meta;
  final Json? overview;
}

class _Entry extends _Row {
  _Entry(this.data);
  final Json data;
}

/// Books for one shop (web: /admin/finance): overview, entries, accounts and month close.
class FinancePage extends StatefulWidget {
  const FinancePage({super.key, required this.shopId});
  final int shopId;

  @override
  State<FinancePage> createState() => _FinancePageState();
}

class _FinancePageState extends State<FinancePage> {
  Json _meta = const {};
  _Month _month = _Month(DateTime(DateTime.now().year, DateTime.now().month));

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    final shop = widget.shopId;
    Future<PageResult<_Row>> load(Object? cursor, String q) async {
      final page = cursor as int? ?? 1;
      _Head? head;
      if (page == 1) {
        final meta = asJson(await api.get('/api/finance/meta', query: {'storeId': shop}));
        if (asBool(meta['needsSetup'])) return (items: <_Row>[_Head(meta, null)], next: null);
        head = _Head(meta, asJson(await api.get('/api/finance/reports/overview', query: {'storeId': shop, 'from': _month.from, 'to': _month.to})));
        _meta = meta;
      }
      final data = asJson(await api.get('/api/finance/entries', query: {'storeId': shop, 'from': _month.from, 'to': _month.to, 'page': page, 'pageSize': 30, if (q.isNotEmpty) 'q': q}));
      final entries = asJsonList(data['entries']);
      return (items: <_Row>[?head, for (final e in entries) _Entry(e)], next: page * asInt(data['pageSize'], 30) < asInt(data['total']) ? page + 1 : null);
    }

    return PagedPage<_Row>(
      key: ValueKey(_month.key),
      title: 'การเงิน ${_month.key}',
      load: load,
      actions: (context, list) => [
        IconButton(
          tooltip: 'Excel และหมวดหมู่',
          icon: const Icon(Icons.table_view),
          onPressed: () => openPage<void>(context, FinanceToolsPage(shopId: shop, from: _month.from, to: _month.to)),
        ),
        IconButton(tooltip: 'เดือนก่อน', icon: const Icon(Icons.chevron_left), onPressed: () => setState(() => _month = _month.shift(-1))),
        IconButton(tooltip: 'เดือนถัดไป', icon: const Icon(Icons.chevron_right), onPressed: () => setState(() => _month = _month.shift(1))),
      ],
      addLabel: 'บันทึกรายการ',
      onAdd: (context, list, items) {
        final head = items.firstOrNull;
        if (head is! _Head || head.overview == null) return showMessage(context, 'กด "เริ่มต้นใช้งาน" ก่อน');
        list.form(context, title: 'บันทึกรายการ', fields: _entryFields(head.meta), onSubmit: (v) async => api.post('/api/finance/entries', {..._entryBody(v), 'storeId': shop}));
      },
      itemBuilder: (context, row, list) => switch (row) {
        _Entry(:final data) => _entry(context, api, list, _meta, data),
        _Head() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _summary(context, api, list, row)),
      },
    );
  }

  List<Widget> _summary(BuildContext context, ApiClient api, ListActions list, _Head data) {
    final shop = widget.shopId;
    if (data.overview == null) {
      return [
        const Empty('ยังไม่ได้เริ่มใช้ระบบการเงินของร้านนี้'),
        Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(onPressed: () => list.run('setup', () async => api.post('/api/finance/setup', {'storeId': shop})), child: const Text('เริ่มต้นใช้งาน')),
        ),
      ];
    }
    final o = data.overview!;
    final current = asJson(o['current']);
    final closed = (data.meta['closedMonths'] as List? ?? const []).contains(_month.key);
    return [
      HeroCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('กำไรสุทธิเดือน ${_month.key}'),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                satang(current['netProfitSatang']),
                style: TextStyle(color: Brand.of(context).onHero, fontSize: 36, fontWeight: FontWeight.w800, letterSpacing: -1),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final (label, value) in [('รายได้', current['totalRevenueSatang']), ('รายจ่าย', asJson(current['expenses'])['netSatang'])])
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: TextStyle(color: Brand.of(context).gold)),
                        Text(satang(value), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      Metric('ยอดขาย ${asInt(asJson(current['sales'])['orders'])} ออเดอร์', satang(asJson(current['sales'])['grossSatang'])),
      Metric('บิลค้างชำระ', satang(asJson(o['openBills'])['totalSatang'])),
      const SectionTitle('เงินในบัญชี'),
      for (final a in asJsonList(o['balances']))
        Row2(
          leading: const IconBadge(Icons.account_balance_wallet),
          title: asString(a['name']),
          subtitle: satang(a['balanceSatang']),
          pill: asBool(a['isActive'], true) ? null : 'ปิดใช้',
          onTap: () => list.form(
            context,
            title: 'แก้ไขบัญชี',
            initial: {...a, 'openingBalance': asInt(a['openingBalanceSatang']) / 100},
            fields: const [
              F('name', 'ชื่อบัญชี', required: true),
              F('type', 'ประเภท', type: FType.choice, required: true, options: _accountTypes),
              F('accountNo', 'เลขบัญชี'),
              F('openingBalance', 'ยอดยกมา', type: FType.decimal),
              F('openingDate', 'ณ วันที่', type: FType.date, required: true),
              F('isActive', 'ใช้งาน', type: FType.toggle),
            ],
            onSubmit: (v) async => api.patch('/api/finance/accounts/${a['accountId']}', {...v, 'openingBalance': v['openingBalance'] ?? 0}),
          ),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton(
              onPressed: () => list.form(
                context,
                title: 'เพิ่มบัญชี',
                fields: const [
                  F('name', 'ชื่อบัญชี', required: true),
                  F('type', 'ประเภท', type: FType.choice, required: true, initial: 'bank', options: _accountTypes),
                  F('accountNo', 'เลขบัญชี'),
                  F('openingBalance', 'ยอดยกมา', type: FType.decimal, initial: 0),
                  F('openingDate', 'ณ วันที่', type: FType.date, required: true),
                ],
                onSubmit: (v) async => api.post('/api/finance/accounts', {...v, 'storeId': shop, 'openingBalance': v['openingBalance'] ?? 0}),
              ),
              child: const Text('เพิ่มบัญชี'),
            ),
            OutlinedButton(
              onPressed: () => list.form(
                context,
                title: 'เพิ่มหมวดหมู่',
                fields: const [
                  F('type', 'ประเภท', type: FType.choice, required: true, initial: 'expense', options: [('income', 'รายรับ'), ('expense', 'รายจ่าย')]),
                  F('name', 'ชื่อหมวดหมู่', required: true),
                  F('excludeFromPnl', 'ไม่นับเป็นกำไร/ขาดทุน', type: FType.toggle),
                ],
                onSubmit: (v) async => api.post('/api/finance/categories', {...v, 'storeId': shop}),
              ),
              child: const Text('เพิ่มหมวดหมู่'),
            ),
            OutlinedButton(
              onPressed: () => list.form(
                context,
                title: 'ตั้งค่าภาษี',
                initial: {'vatRegistered': asJson(data.meta['settings'])['vatRegistered'], 'vatRatePercent': asInt(asJson(data.meta['settings'])['vatRateBp'], 700) / 100},
                fields: const [
                  F('vatRegistered', 'จด VAT', type: FType.toggle),
                  F('vatRatePercent', 'อัตรา VAT (%)', type: FType.decimal, required: true),
                ],
                onSubmit: (v) async => api.patch('/api/finance/settings', {...v, 'storeId': shop}),
              ),
              child: const Text('ตั้งค่าภาษี'),
            ),
            if (closed)
              OutlinedButton(
                onPressed: () => list.form(
                  context,
                  title: 'เปิดงวด ${_month.key} อีกครั้ง',
                  fields: const [F('reason', 'เหตุผล', required: true)],
                  onSubmit: (v) async => api.post('/api/finance/periods/reopen', {...v, 'storeId': shop, 'yearMonth': _month.key}),
                ),
                child: const Text('เปิดงวดอีกครั้ง'),
              )
            else
              OutlinedButton(
                onPressed: () => list.confirmRun(
                  context,
                  'close',
                  () async => api.post('/api/finance/periods', {'storeId': shop, 'yearMonth': _month.key}),
                  title: 'ปิดงวด ${_month.key}?',
                  body: 'ปิดแล้วจะแก้รายการของเดือนนี้ไม่ได้จนกว่าจะเปิดงวดใหม่',
                  ok: 'ปิดงวด',
                ),
                child: const Text('ปิดงวดเดือนนี้'),
              ),
          ],
        ),
      ),
      SectionTitle(closed ? 'รายการ (ปิดงวดแล้ว)' : 'รายการ'),
      if (asInt(asJson(current['sales'])['orders']) == 0 && asInt(asJson(current['expenses'])['netSatang']) == 0) const Empty('ยังไม่มีรายการเดือนนี้'),
    ];
  }

  Widget _entry(BuildContext context, ApiClient api, ListActions list, Json meta, Json e) {
    final voided = e['status'] == 'voided';
    final sign = e['type'] == 'income' ? '+' : (e['type'] == 'expense' ? '−' : '');
    return Row2(
      title: asStringOrNull(e['categoryName']) ?? (e['type'] == 'transfer' ? 'โอน → ${asString(e['toAccountName'])}' : 'ไม่ระบุหมวด'),
      pill: voided ? 'ยกเลิกแล้ว' : null,
      pillColor: Theme.of(context).colorScheme.error,
      subtitle: [
        '${thaiDate(e['entryDate'])} · ${asString(e['accountName'])}',
        [asStringOrNull(e['counterparty']), asStringOrNull(e['description'])].whereType<String>().join(' · '),
      ].where((s) => s.isNotEmpty).join('\n'),
      trailing: Text('$sign${satang(e['amountSatang'])}', style: Theme.of(context).textTheme.titleMedium?.copyWith(decoration: voided ? TextDecoration.lineThrough : null)),
      onTap: voided
          ? null
          : () => showModalBottomSheet<void>(
              context: context,
              builder: (sheet) => SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.edit),
                      title: const Text('แก้ไขรายการ'),
                      onTap: () {
                        Navigator.pop(sheet);
                        list.form(
                          context,
                          title: 'แก้ไขรายการ',
                          fields: _entryFields(meta).skip(1).toList(),
                          initial: {...e, 'amount': asInt(e['amountSatang']) / 100},
                          onSubmit: (v) async => api.patch('/api/finance/entries/${e['id']}', {..._entryBody(v), 'expectedUpdatedAt': e['updatedAt']}),
                        );
                      },
                    ),
                    if (e['attachmentUrl'] != null) ListTile(leading: const Icon(Icons.receipt), title: const Text('ดูใบเสร็จ'), onTap: () => openUrl(asString(e['attachmentUrl']))),
                    ListTile(
                      leading: const Icon(Icons.history),
                      title: const Text('ประวัติการแก้ไข'),
                      onTap: () {
                        Navigator.pop(sheet);
                        openPage<void>(context, EntryHistoryPage(entryId: asInt(e['id'])));
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.block),
                      title: const Text('ยกเลิกรายการ'),
                      onTap: () {
                        Navigator.pop(sheet);
                        list.form(
                          context,
                          title: 'ยกเลิกรายการ',
                          save: 'ยืนยันยกเลิก',
                          fields: const [F('reason', 'เหตุผล (อย่างน้อย 3 ตัวอักษร)', required: true)],
                          onSubmit: (v) async => api.post('/api/finance/entries/${e['id']}/void', v),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  List<F> _entryFields(Json meta) {
    final accounts = [
      for (final a in asJsonList(meta['accounts']))
        if (asBool(a['isActive'], true)) (asInt(a['accountId'] ?? a['id']), asString(a['name'])),
    ];
    final categories = [
      for (final c in asJsonList(meta['categories']))
        if (asBool(c['isActive'], true)) (asInt(c['id']), '${c['type'] == 'income' ? 'รับ' : 'จ่าย'} · ${c['name']}'),
    ];
    return [
      const F('type', 'ประเภท', type: FType.choice, required: true, initial: 'expense', options: _types),
      F('entryDate', 'วันที่', type: FType.date, required: true, initial: isoDay(DateTime.now())),
      const F('amount', 'จำนวนเงิน (บาท)', type: FType.decimal, required: true),
      F('accountId', 'บัญชี', type: FType.choice, required: true, options: accounts),
      F('toAccountId', 'ไปบัญชี', type: FType.choice, required: true, options: accounts, visible: (v) => v['type'] == 'transfer' || v['toAccountId'] != null),
      F('categoryId', 'หมวดหมู่', type: FType.choice, options: categories, visible: (v) => v['type'] != 'transfer'),
      const F('vat', 'VAT ในยอดนี้ (บาท)', type: FType.decimal),
      const F('counterparty', 'คู่ค้า / ผู้รับเงิน'),
      const F('reference', 'เลขที่เอกสาร'),
      const F('description', 'รายละเอียด', type: FType.multiline),
      const F('attachmentUrl', 'รูปใบเสร็จ', type: FType.image),
    ];
  }

  Json _entryBody(Json v) => {...v}..removeWhere((k, value) => value == null && (k == 'vat' || k == 'toAccountId' || k == 'categoryId'));
}
