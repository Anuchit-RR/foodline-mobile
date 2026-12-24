import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:foodline_core/foodline_core.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'kit.dart';

const _tableFields = [
  F('name', 'ชื่อโต๊ะ', required: true, hint: 'เช่น 1, A2'),
  F('label', 'คำอธิบาย (ไม่บังคับ)', hint: 'เช่น ริมหน้าต่าง'),
  F('sortOrder', 'ลำดับการแสดง', type: FType.integer, initial: 0),
];

class TablesPage extends StatelessWidget {
  const TablesPage({super.key, required this.shopId});
  final int shopId;

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    return DataPage<List<Json>>(
      title: 'โต๊ะและ QR',
      load: () => getList(api, '/api/tables', query: {'storeId': shopId, 'all': 1}),
      addLabel: 'เพิ่มโต๊ะ',
      onAdd: (context, list, _) =>
          list.form(context, title: 'เพิ่มโต๊ะ', fields: _tableFields, onSubmit: (v) async => api.post('/api/tables', {...v, 'storeId': shopId, 'sortOrder': v['sortOrder'] ?? 0})),
      actions: (context, list) => [
        IconButton(
          tooltip: 'เพิ่มหลายโต๊ะ',
          icon: const Icon(Icons.library_add),
          onPressed: () => list.form(
            context,
            title: 'เพิ่มหลายโต๊ะ',
            fields: const [
              F('prefix', 'ตัวอักษรนำหน้า (ไม่บังคับ)', hint: 'เช่น A จะได้ A1, A2'),
              F('from', 'จากเลข', type: FType.integer, required: true, initial: 1),
              F('to', 'ถึงเลข', type: FType.integer, required: true, initial: 10),
            ],
            onSubmit: (v) async {
              final from = v['from'] as int, to = v['to'] as int;
              if (to < from || to - from >= 200) throw const ApiException('ช่วงเลขไม่ถูกต้อง (ครั้งละไม่เกิน 200 โต๊ะ)');
              await api.post('/api/tables', {
                'storeId': shopId,
                'tables': [
                  for (var i = from; i <= to; i++) {'name': '${v['prefix'] ?? ''}$i', 'sortOrder': i},
                ],
              });
            },
          ),
        ),
      ],
      children: (context, tables, list) => [
        if (tables.isEmpty) const Empty('ยังไม่มีโต๊ะ'),
        for (final t in tables)
          Row2(
            leading: const IconBadge(Icons.table_restaurant),
            title: 'โต๊ะ ${asString(t['name'])}',
            subtitle: asStringOrNull(t['label']),
            pill: asBool(t['isActive'], true) ? null : 'ปิดใช้',
            pillColor: Brand.of(context).warning,
            onTap: () => openPage<void>(context, TableQrPage(table: t)).then((_) => list.reload()),
            trailing: PopupMenuButton<String>(
              onSelected: (action) {
                if (action == 'edit') {
                  list.form(context, title: 'แก้ไขโต๊ะ', fields: _tableFields, initial: t, onSubmit: (v) async => api.put('/api/tables/${t['id']}', {...v, 'sortOrder': v['sortOrder'] ?? 0}));
                } else if (action == 'toggle') {
                  list.run('table-${t['id']}', () async => api.put('/api/tables/${t['id']}', {'isActive': !asBool(t['isActive'], true)}));
                } else {
                  list.confirmRun(
                    context,
                    'table-${t['id']}',
                    () async => api.delete('/api/tables/${t['id']}'),
                    title: 'ลบโต๊ะ ${t['name']}?',
                    body: 'QR ที่พิมพ์ไว้ของโต๊ะนี้จะใช้ไม่ได้อีก',
                    ok: 'ลบโต๊ะ',
                  );
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('แก้ไข')),
                PopupMenuItem(value: 'toggle', child: Text(asBool(t['isActive'], true) ? 'ปิดใช้โต๊ะ' : 'เปิดใช้โต๊ะ')),
                const PopupMenuItem(value: 'delete', child: Text('ลบ')),
              ],
            ),
          ),
      ],
    );
  }
}

class TableQrPage extends StatefulWidget {
  const TableQrPage({super.key, required this.table});
  final Json table;

  @override
  State<TableQrPage> createState() => _TableQrPageState();
}

class _TableQrPageState extends State<TableQrPage> {
  late String? _token = asStringOrNull(widget.table['qrToken']);

  Future<void> _rotate() async {
    if (!await confirm(context, title: 'สร้าง QR ใหม่?', body: 'QR เก่าที่พิมพ์ไว้จะใช้ไม่ได้ทันที', ok: 'สร้างใหม่', danger: true)) return;
    if (!mounted) return;
    try {
      final data = asJson(await apiOf(context).post('/api/tables/${widget.table['id']}/rotate-token'));
      if (mounted) setState(() => _token = asStringOrNull(data['qrToken']));
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final url = _token == null ? null : '${AppConfig.apiBaseUrl}/t/$_token';
    return Scaffold(
      appBar: AppBar(title: Text('QR โต๊ะ ${widget.table['name']}')),
      body: url == null
          ? const Center(child: Text('บัญชีนี้ไม่มีสิทธิ์ดู QR ของร้าน'))
          : ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Brand.of(context).gold, width: 2),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'โต๊ะ ${widget.table['name']}',
                        style: const TextStyle(color: Colors.black, fontSize: 26, fontWeight: FontWeight.w800),
                      ),
                      QrImageView(data: url, backgroundColor: Colors.white),
                      const Text('สแกนเพื่อสั่งอาหาร', style: TextStyle(color: Colors.black)),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: url));
                    if (context.mounted) showMessage(context, 'คัดลอกลิงก์แล้ว');
                  },
                  icon: const Icon(Icons.copy),
                  label: const Text('คัดลอกลิงก์'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(onPressed: _rotate, icon: const Icon(Icons.refresh), label: const Text('สร้าง QR ใหม่')),
              ],
            ),
    );
  }
}
