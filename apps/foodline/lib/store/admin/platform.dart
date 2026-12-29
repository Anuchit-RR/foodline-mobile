import 'package:flutter/material.dart';
import 'package:foodline_core/foodline_core.dart';

import 'kit.dart';

/// Super admin: open and close shops (web: /admin/stores).
class ShopsPage extends StatelessWidget {
  const ShopsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    return DataPage<List<Json>>(
      title: 'ร้านทั้งหมด',
      load: () => getList(api, '/api/stores'),
      addLabel: 'สร้างร้าน',
      onAdd: (context, list, _) => list.form(
        context,
        title: 'สร้างร้านใหม่',
        intro: 'ตั้งค่าที่เหลือ (เวลาเปิดปิด จัดส่ง บัญชีรับเงิน) ได้ที่ตั้งค่าร้านหลังสร้างแล้ว',
        fields: const [F('name', 'ชื่อร้าน', required: true), F('code', 'รหัสร้าน (อังกฤษ ตัวเลข ขีด)', required: true), F('description', 'คำอธิบาย')],
        onSubmit: (v) async => api.post('/api/stores', v),
      ),
      children: (context, shops, list) => [
        for (final s in shops)
          Row2(
            title: asString(s['name']),
            subtitle: '${asString(s['code'])} · ${asInt(asJson(s['_count'])['menus'])} เมนู · ${asInt(asJson(s['_count'])['orders'])} ออเดอร์',
            trailing: IconButton(
              tooltip: 'ลบร้าน ${asString(s['name'])}',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => list.confirmRun(
                context,
                'delete-${s['id']}',
                () async => api.delete('/api/stores/${asInt(s['id'])}'),
                title: 'ลบร้าน "${asString(s['name'])}"?',
                body: 'ลบถาวร รวมเมนูและการตั้งค่าของร้าน กู้คืนไม่ได้ (ร้านที่มีออเดอร์หรือรายการการเงินจะลบไม่ได้)',
                ok: 'ลบถาวร',
              ),
            ),
          ),
      ],
    );
  }
}

String _span(Json window) {
  String hm(Object? m) => '${(asInt(m) ~/ 60).toString().padLeft(2, '0')}:${(asInt(m) % 60).toString().padLeft(2, '0')}';
  return switch (asString(window['kind'])) {
    'none' => 'ไม่ต้องรัน',
    'always' => 'ตลอด 24 ชั่วโมง (มีร้านที่ยังไม่ได้ตั้งเวลาเปิดปิด)',
    _ => [for (final r in window['ranges'] as List? ?? const []) '${hm((r as List)[0])}–${hm(r[1])}'].join(', '),
  };
}

/// When the outside scheduler has to call the server (web: the cron card on the shops page).
class CronPage extends StatelessWidget {
  const CronPage({super.key});

  @override
  Widget build(BuildContext context) => DataPage<Json>(
    title: 'ช่วงเวลา cron',
    load: () async => asJson(await apiOf(context).get('/api/cron-window')),
    children: (context, data, list) => [
      Row2(title: 'เตือนออเดอร์ / ปฏิเสธอัตโนมัติ', subtitle: _span(asJson(data['service']))),
      Row2(title: 'หมดเวลาเสนองานไรเดอร์', subtitle: _span(asJson(data['delivery']))),
      const SectionTitle('เวลาของแต่ละร้าน'),
      for (final s in asJsonList(data['stores']))
        Row2(title: asString(s['name']), subtitle: '${asStringOrNull(s['openTime']) ?? '–'} ถึง ${asStringOrNull(s['closeTime']) ?? '–'}', pill: asBool(s['deliveryCapable']) ? 'ส่งได้' : null),
    ],
  );
}
