/// Super admin: check a new store's or rider's identity, then approve or turn down.
library;

import 'package:flutter/material.dart';
import 'package:foodline_core/foodline_core.dart';

import 'kit.dart';

class ApplicationsPage extends StatelessWidget {
  const ApplicationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    return DataPage<List<Json>>(
      title: 'ใบสมัครใหม่',
      load: () => getList(api, '/api/admin/applications'),
      children: (context, rows, list) => [
        if (rows.isEmpty) const Empty('ไม่มีใบสมัครที่รอตรวจ'),
        for (final a in rows)
          Row2(
            title: a['kind'] == 'store' ? asString(a['storeName']) : asString(a['fullName']),
            subtitle: '${asString(a['fullName'])} · ${asString(a['phone'])} · ${thaiDate(a['createdAt'])}',
            pill: a['kind'] == 'store' ? 'ร้านค้า' : 'ไรเดอร์',
            onTap: () async {
              await openPage<void>(context, ApplicationPage(application: a));
              list.reload();
            },
          ),
      ],
    );
  }
}

class ApplicationPage extends StatefulWidget {
  const ApplicationPage({super.key, required this.application});
  final Json application;

  @override
  State<ApplicationPage> createState() => _ApplicationPageState();
}

class _ApplicationPageState extends State<ApplicationPage> {
  late final Future<String?> _token = apiOf(context).tokens.read();
  bool _busy = false;

  Future<void> _decide(bool approve) async {
    final api = apiOf(context);
    String? note;
    if (approve) {
      if (!await confirm(context, title: 'อนุมัติใบสมัครนี้?', body: 'ตรวจแล้วว่าหน้าตรงกับบัตร และชื่อตรงกับที่กรอก', ok: 'อนุมัติ')) return;
    } else {
      note = (await askText(context, title: 'เหตุผลที่ไม่อนุมัติ (ผู้สมัครจะเห็น)', ok: 'ไม่อนุมัติ'))?.trim();
      if (note == null || note.isEmpty) return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await api.patch('/api/admin/applications/${asInt(widget.application['id'])}', {'action': approve ? 'approve' : 'reject', 'note': ?note});
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showMessage(context, e.message);
    }
  }

  Widget _photo(String token, String which, String label) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionTitle(label),
      ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: InteractiveViewer(
          child: Image.network(
            '${AppConfig.apiBaseUrl}/api/admin/applications/${asInt(widget.application['id'])}/image?which=$which',
            headers: {'Authorization': 'Bearer $token', 'x-foodline-client': 'mobile'},
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Padding(
              padding: EdgeInsets.all(32),
              child: Text('โหลดรูปไม่ได้', textAlign: TextAlign.center),
            ),
          ),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final a = widget.application;
    final lines = {
      'ประเภท': a['kind'] == 'store' ? 'ร้านค้า' : 'ไรเดอร์',
      if (a['kind'] == 'store') 'ชื่อร้าน': asString(a['storeName']),
      if (a['kind'] == 'store') 'ที่อยู่': asString(a['storeAddress']),
      'ชื่อ-นามสกุล': asString(a['fullName']),
      'เบอร์โทร': '${asString(a['phone'])}${asBool(a['phoneVerified']) ? ' (ยืนยัน OTP แล้ว)' : ' (ยังไม่ได้ยืนยัน OTP)'}',
      'อีเมล': asString(a['email']),
      'เลขบัตร 4 ตัวท้าย': asString(a['idCardLast4']),
    };
    return Scaffold(
      appBar: AppBar(title: const Text('ตรวจใบสมัคร')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GroupCard(
            children: [
              for (final e in lines.entries)
                if (e.value.isNotEmpty) ListTile(title: Text(e.value), subtitle: Text(e.key)),
            ],
          ),
          FutureBuilder<String?>(
            future: _token,
            builder: (context, snapshot) => snapshot.data == null
                ? const SizedBox(height: 120, child: Center(child: CircularProgressIndicator()))
                : Column(children: [_photo(snapshot.data!, 'id', 'บัตรประชาชน'), _photo(snapshot.data!, 'selfie', 'รูปคู่บัตร')]),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _busy ? null : () => _decide(true), child: const Text('อนุมัติ')),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _busy ? null : () => _decide(false), child: const Text('ไม่อนุมัติ')),
        ],
      ),
    );
  }
}
