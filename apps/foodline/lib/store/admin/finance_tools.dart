import 'dart:typed_data';

import 'package:dio/dio.dart' show FormData, MultipartFile;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:foodline_core/foodline_core.dart';
import 'package:share_plus/share_plus.dart';

import 'kit.dart';

const _xlsx = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

/// Gets a file from the server and hands it to the phone's share sheet (save, mail, LINE).
Future<void> shareDownload(BuildContext context, String path, {required Map<String, dynamic> query, required String name}) async {
  try {
    showMessage(context, 'กำลังเตรียมไฟล์…');
    final bytes = await apiOf(context).bytes(path, query: query);
    final mime = name.endsWith('.csv') ? 'text/csv' : _xlsx;
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(Uint8List.fromList(bytes), mimeType: mime)],
        fileNameOverrides: [name],
      ),
    );
  } on ApiException catch (e) {
    if (context.mounted) showMessage(context, e.message);
  }
}

/// Excel in and out, and the categories (web: /admin/finance ledger and settings).
class FinanceToolsPage extends StatefulWidget {
  const FinanceToolsPage({super.key, required this.shopId, required this.from, required this.to});
  final int shopId;
  final String from;
  final String to;

  @override
  State<FinanceToolsPage> createState() => _FinanceToolsPageState();
}

class _FinanceToolsPageState extends State<FinanceToolsPage> {
  bool _busy = false;

  Future<void> _import() async {
    final api = apiOf(context);
    final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['xlsx']);
    if (file == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final bytes = await file.xFile.readAsBytes();
      FormData form(String mode, {bool duplicates = false}) =>
          FormData.fromMap({'storeId': '${widget.shopId}', 'mode': mode, 'confirmDuplicates': '$duplicates', 'file': MultipartFile.fromBytes(bytes, filename: file.name)});
      final preview = asJson(await api.post('/api/finance/import', form('preview')));
      final sum = asJson(preview['summary']);
      if (!mounted) return;
      final errors = asInt(sum['errors']), duplicates = asInt(sum['duplicates']);
      if (!asBool(preview['canApply']) || errors > 0) {
        final bad = [
          for (final r in asJsonList(preview['rows']))
            if (asString(r['status']) == 'error') 'แถว ${asInt(r['rowNumber'])}: ${(r['errors'] as List?)?.join(', ') ?? ''}',
        ];
        await showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(preview['alreadyImportedBatchId'] != null ? 'ไฟล์นี้นำเข้าไปแล้ว' : 'ไฟล์มี $errors แถวที่ต้องแก้'),
            content: SingleChildScrollView(child: Text(bad.take(20).join('\n'))),
            actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('ปิด'))],
          ),
        );
        return;
      }
      final ok = await confirm(
        context,
        title: 'นำเข้า ${asInt(sum['rows'])} รายการ?',
        body: 'รายรับ ${baht(asInt(sum['incomeSatang']) / 100)}\nรายจ่าย ${baht(asInt(sum['expenseSatang']) / 100)}${duplicates > 0 ? '\n\n⚠️ มี $duplicates รายการหน้าตาซ้ำกับที่มีอยู่' : ''}',
        ok: 'นำเข้า',
      );
      if (!ok) return;
      final done = asJson(await api.post('/api/finance/import', form('apply', duplicates: duplicates > 0)));
      if (mounted) showMessage(context, 'นำเข้าแล้ว ${asInt(done['created'])} รายการ');
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shop = widget.shopId;
    final range = {'storeId': shop, 'from': widget.from, 'to': widget.to};
    final stamp = '${widget.from}_${widget.to}';
    return DataPage<List<Json>>(
      title: 'Excel และหมวดหมู่',
      load: () => getList(apiOf(context), '/api/finance/categories', query: {'storeId': shop}),
      children: (context, categories, list) => [
        SectionTitle('ส่งออก ${thaiDate(widget.from)} – ${thaiDate(widget.to)}'),
        Row2(
          leading: const Icon(Icons.table_view),
          title: 'รายการรับจ่าย (Excel)',
          onTap: () => shareDownload(context, '/api/finance/export', query: {...range, 'kind': 'ledger', 'format': 'xlsx'}, name: 'ledger_$stamp.xlsx'),
        ),
        Row2(
          leading: const Icon(Icons.description),
          title: 'รายการรับจ่าย (CSV)',
          onTap: () => shareDownload(context, '/api/finance/export', query: {...range, 'kind': 'ledger', 'format': 'csv'}, name: 'ledger_$stamp.csv'),
        ),
        Row2(
          leading: const Icon(Icons.summarize),
          title: 'ชุดรายงานสำหรับบัญชี (Excel)',
          onTap: () => shareDownload(context, '/api/finance/export', query: {...range, 'kind': 'pack'}, name: 'reports_$stamp.xlsx'),
        ),
        const SectionTitle('นำเข้า'),
        Row2(
          leading: const Icon(Icons.download),
          title: 'ดาวน์โหลดแบบฟอร์มเปล่า',
          onTap: () => shareDownload(context, '/api/finance/import/template', query: {'storeId': shop}, name: 'import_template.xlsx'),
        ),
        Row2(leading: const Icon(Icons.upload_file), title: _busy ? 'กำลังนำเข้า…' : 'เลือกไฟล์ Excel เพื่อนำเข้า', onTap: _busy ? null : _import),
        const SectionTitle('หมวดหมู่ (แตะเพื่อแก้ชื่อ)'),
        for (final c in categories)
          Row2(
            title: asString(c['name']),
            subtitle: asString(c['type']) == 'income' ? 'รายรับ' : 'รายจ่าย',
            pill: asBool(c['isActive'], true) ? null : 'ปิดใช้',
            onTap: () => list.form(
              context,
              title: 'แก้หมวดหมู่',
              initial: c,
              fields: const [
                F('name', 'ชื่อหมวดหมู่', required: true),
                F('isActive', 'ใช้งาน', type: FType.toggle),
                F('excludeFromPnl', 'ไม่นับเป็นกำไร/ขาดทุน', type: FType.toggle),
              ],
              onSubmit: (v) async => apiOf(context).patch('/api/finance/categories/${asInt(c['id'])}', v),
            ),
          ),
      ],
    );
  }
}

const _actions = {'create': 'สร้าง', 'update': 'แก้ไข', 'void': 'ยกเลิก', 'import': 'นำเข้า'};

/// Who changed an entry, and when.
class EntryHistoryPage extends StatelessWidget {
  const EntryHistoryPage({super.key, required this.entryId});
  final int entryId;

  @override
  Widget build(BuildContext context) => DataPage<List<Json>>(
    title: 'ประวัติการแก้ไข',
    load: () => getList(apiOf(context), '/api/finance/entries/$entryId/history'),
    children: (context, rows, list) => [
      for (final r in rows)
        Row2(title: _actions[asString(r['action']).split('.').last] ?? asString(r['action']), subtitle: '${dayAndClock(asDate(r['createdAt']))} · ${asStringOrNull(r['actorLabel']) ?? '-'}'),
      if (rows.isEmpty) const Empty('ยังไม่มีประวัติ'),
    ],
  );
}
