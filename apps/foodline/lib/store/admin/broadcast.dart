import 'package:flutter/material.dart';
import 'package:foodline_core/foodline_core.dart';

import 'ai_ideas.dart';
import 'kit.dart';

const _segments = [
  ('Champion', 'ลูกค้าชั้นยอด'),
  ('Loyal', 'ลูกค้าประจำ'),
  ('Potential Loyalist', 'มีแววเป็นประจำ'),
  ('Big Spender', 'จ่ายหนัก'),
  ('At Risk', 'เสี่ยงหาย'),
  ('New Customer', 'ลูกค้าใหม่'),
  ('About to Lapse', 'ใกล้จะหาย'),
  ('Lapsed', 'หายไปแล้ว'),
];
const _templates = [('new_menu', 'เมนูใหม่'), ('promotion', 'โปรโมชั่น'), ('coupon', 'แจกคูปอง'), ('winback', 'ชวนลูกค้ากลับมา'), ('points_expiring', 'แต้มใกล้หมดอายุ'), ('custom', 'ข้อความเอง')];
const _triggers = [('rfm_segment', 'ตามกลุ่มลูกค้า'), ('inactive_days', 'ไม่ได้สั่งมานาน'), ('points_expiring', 'แต้มใกล้หมดอายุ'), ('first_order', 'หลังสั่งครั้งแรก')];
const _statuses = {'draft': 'ร่าง', 'scheduled': 'ตั้งเวลาแล้ว', 'sending': 'กำลังส่ง', 'sent': 'ส่งแล้ว', 'cancelled': 'ยกเลิก', 'failed': 'ส่งไม่สำเร็จ'};

const _contentFields = [
  F('template', 'รูปแบบ', type: FType.choice, required: true, initial: 'custom', options: _templates),
  F('title', 'หัวข้อข้อความ', required: true),
  F('body', 'ข้อความ', type: FType.multiline),
  F('imageUrl', 'รูปประกอบ', type: FType.image),
  F('ctaLabel', 'ข้อความบนปุ่ม', hint: 'เช่น สั่งเลย'),
];

const _couponFields = [
  F('withCoupon', 'แนบคูปอง', type: FType.toggle),
  F('discountType', 'ส่วนลดเป็น', type: FType.choice, initial: 'fixed', options: [('fixed', 'บาท'), ('percent', 'เปอร์เซ็นต์')], visible: _hasCoupon),
  F('value', 'มูลค่าส่วนลด', type: FType.integer, required: true, visible: _hasCoupon),
  F('minSpend', 'ยอดขั้นต่ำ (บาท)', type: FType.integer, visible: _hasCoupon),
  F('validDays', 'ใช้ได้กี่วัน', type: FType.integer, required: true, initial: 7, visible: _hasCoupon),
];

bool _hasCoupon(Map<String, Object?> v) => v['withCoupon'] == true;

Json _content(Json v, Json old) => {
  ...old,
  'title': v['title'],
  'body': v['body'] ?? '',
  'imageUrl': v['imageUrl'],
  'ctaLabel': v['ctaLabel'],
  'coupon': v['withCoupon'] == true ? {'discountType': v['discountType'], 'value': v['value'], 'minSpend': v['minSpend'] ?? 0, 'validDays': v['validDays']} : null,
};

Json _initialContent(Json row) {
  final content = asJson(row['content']);
  return {...content, ...asJson(content['coupon']), 'withCoupon': content['coupon'] != null, 'template': row['template']};
}

class BroadcastPage extends StatelessWidget {
  const BroadcastPage({super.key, required this.shopId});
  final int shopId;

  static const _fields = [
    F('name', 'ชื่อ Broadcast', required: true),
    ..._contentFields,
    ..._couponFields,
    F('segments', 'ส่งถึงกลุ่ม', type: FType.multi, options: _segments, hint: 'ไม่เลือก = ลูกค้าทุกคนที่ส่งได้'),
    F('inactiveDaysMin', 'เฉพาะคนที่ไม่ได้สั่งเกิน (วัน)', type: FType.integer),
    F('frequencyCapDays', 'ไม่ส่งซ้ำคนเดิมภายใน (วัน)', type: FType.integer, initial: 7),
    F('holdoutPercent', 'กันไว้ไม่ส่งเพื่อวัดผล (%)', type: FType.integer, initial: 0),
    F('action', 'เมื่อกดบันทึก', type: FType.choice, required: true, initial: 'draft', options: [('draft', 'เก็บเป็นร่าง'), ('now', 'ส่งทันที'), ('schedule', 'ตั้งเวลาส่ง')]),
    F('scheduledAt', 'เวลาส่ง', type: FType.dateTime, required: true, visible: _scheduled),
  ];

  static bool _scheduled(Map<String, Object?> v) => v['action'] == 'schedule';

  Json _audience(Json v, Json old) => {...old, 'segments': v['segments'], 'inactiveDaysMin': v['inactiveDaysMin']};

  Json _body(Json v, Json old) => {
    'name': v['name'],
    'template': v['template'],
    'content': _content(v, asJson(old['content'])),
    'audience': _audience(v, asJson(old['audience'])),
    'frequencyCapDays': v['frequencyCapDays'] ?? 0,
    'holdoutPercent': v['holdoutPercent'] ?? 0,
    'action': v['action'],
    'scheduledAt': v['scheduledAt'],
  };

  /// Sending costs LINE message quota and cannot be taken back, so say how many first.
  Future<void> _save(BuildContext context, Json body, Future<void> Function() send) async {
    if (body['action'] != 'draft') {
      final preview = asJson(
        await apiOf(context).post('/api/broadcasts/preview', {'storeId': shopId, 'audience': body['audience'], 'frequencyCapDays': body['frequencyCapDays'], 'holdoutPercent': body['holdoutPercent']}),
      );
      if (!context.mounted) return;
      final ok = await confirm(
        context,
        title: 'ส่งถึงลูกค้า ${asInt(preview['sendCount'])} คน?',
        body: 'ข้อความจะใช้โควต้า LINE ของร้าน และเรียกคืนไม่ได้เมื่อส่งแล้ว',
        ok: body['action'] == 'now' ? 'ส่งเลย' : 'ตั้งเวลา',
      );
      if (!ok) throw const ApiException('ยังไม่ได้ส่ง');
    }
    await send();
  }

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    return DataPage<Json>(
      title: 'Broadcast',
      load: () async => asJson(await api.get('/api/broadcasts', query: {'storeId': shopId})),
      addLabel: 'สร้างข้อความ',
      onAdd: (context, list, _) => list.form(
        context,
        title: 'สร้าง Broadcast',
        fields: _fields,
        onSubmit: (v) async {
          final body = {..._body(v, const {}), 'storeId': shopId};
          await _save(context, body, () async => api.post('/api/broadcasts', body));
        },
      ),
      actions: (context, list) => [
        IconButton(
          tooltip: 'AI ช่วยคิดแคมเปญ',
          icon: const Icon(Icons.auto_awesome),
          onPressed: () async {
            await openPage<void>(context, AiIdeasPage(shopId: shopId));
            list.reload();
          },
        ),
        IconButton(
          tooltip: 'กฎส่งอัตโนมัติ',
          icon: const Icon(Icons.auto_mode),
          onPressed: () => openPage<void>(context, BroadcastRulesPage(shopId: shopId)),
        ),
      ],
      children: (context, data, list) {
        final overview = asJson(data['overview']);
        final rows = asJsonList(data['broadcasts']);
        return [
          Metric('ลูกค้าที่ส่งถึงได้', '${asInt(overview['reachable'])} คน'),
          Metric('ยอดขายจากแคมเปญเดือนนี้', baht(asInt(overview['attributedRevenue'])), color: Brand.of(context).gold),
          if (rows.isEmpty) const Empty('ยังไม่มีข้อความ'),
          for (final b in rows)
            Row2(
              title: asString(b['name']),
              pill: _statuses[b['status']] ?? asString(b['status']),
              pillColor: b['status'] == 'sent' ? Brand.of(context).success : Brand.of(context).warning,
              subtitle: [
                thaiDate(b['sentAt'] ?? b['scheduledAt'] ?? b['createdAt']),
                if (asInt(b['sentCount']) > 0) 'ส่ง ${asInt(b['sentCount'])} คน',
                if (b['results'] != null) 'คลิก ${asInt(asJson(b['results'])['clicks'])}',
              ].join(' · '),
              onTap: const ['draft', 'scheduled'].contains(b['status'])
                  ? () async {
                      final detail = asJson(await api.get('/api/broadcasts/${b['id']}'));
                      final current = detail['broadcast'] is Map ? asJson(detail['broadcast']) : detail;
                      if (!context.mounted) return;
                      await list.form(
                        context,
                        title: 'แก้ไข Broadcast',
                        fields: _fields,
                        initial: {
                          ..._initialContent(current),
                          ...asJson(current['audience']),
                          'name': current['name'],
                          'frequencyCapDays': current['frequencyCapDays'],
                          'holdoutPercent': current['holdoutPercent'],
                          'action': 'draft',
                        },
                        onSubmit: (v) async {
                          final body = _body(v, current);
                          await _save(context, body, () async => api.patch('/api/broadcasts/${b['id']}', body));
                        },
                      );
                    }
                  : null,
              trailing: b['status'] == 'sending'
                  ? null
                  : IconButton(
                      tooltip: 'ลบ',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => list.confirmRun(context, 'bc-${b['id']}', () async => api.delete('/api/broadcasts/${b['id']}'), title: 'ลบ ${b['name']}?', ok: 'ลบ'),
                    ),
            ),
        ];
      },
    );
  }
}

class BroadcastRulesPage extends StatelessWidget {
  const BroadcastRulesPage({super.key, required this.shopId});
  final int shopId;

  static bool _bySegment(Map<String, Object?> v) => v['trigger'] == 'rfm_segment';
  static bool _byDays(Map<String, Object?> v) => v['trigger'] == 'inactive_days' || v['trigger'] == 'points_expiring';

  static const _fields = [
    F('name', 'ชื่อกฎ', required: true),
    F('trigger', 'ส่งเมื่อ', type: FType.choice, required: true, initial: 'inactive_days', options: _triggers),
    F('segments', 'กลุ่มลูกค้า', type: FType.multi, options: _segments, required: true, visible: _bySegment),
    F('days', 'จำนวนวัน', type: FType.integer, required: true, initial: 30, visible: _byDays),
    ..._contentFields,
    ..._couponFields,
    F('cooldownDays', 'ไม่ส่งซ้ำคนเดิมภายใน (วัน)', type: FType.integer, initial: 30),
    F('sendHour', 'ส่งตอนกี่โมง (0-23)', type: FType.integer, initial: 9),
    F('isActive', 'เปิดใช้กฎ', type: FType.toggle),
  ];

  Json _body(Json v, Json old) => {
    'storeId': shopId,
    'name': v['name'],
    'trigger': v['trigger'],
    'params': {if (v['segments'] != null) 'segments': v['segments'], if (v['days'] != null) 'days': v['days']},
    'template': v['template'],
    'content': _content(v, asJson(old['content'])),
    'isActive': v['isActive'],
    'cooldownDays': v['cooldownDays'] ?? 30,
    'sendHour': v['sendHour'] ?? 9,
  };

  Json _initial(Json r) => {...r, ...asJson(r['params']), ..._initialContent(r)};

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    return DataPage<List<Json>>(
      title: 'กฎส่งอัตโนมัติ',
      load: () => getList(api, '/api/broadcast-rules', query: {'storeId': shopId}),
      addLabel: 'เพิ่มกฎ',
      onAdd: (context, list, _) => list.form(
        context,
        title: 'เพิ่มกฎ',
        intro: 'กฎที่เปิดใช้จะส่งข้อความหาลูกค้าเองและใช้โควต้า LINE',
        fields: _fields,
        onSubmit: (v) async => api.post('/api/broadcast-rules', _body(v, const {})),
      ),
      children: (context, rules, list) => [
        if (rules.isEmpty) const Empty('ยังไม่มีกฎ'),
        for (final r in rules)
          Row2(
            title: asString(r['name']),
            subtitle: '${_triggers.where((t) => t.$1 == r['trigger']).map((t) => t.$2).firstOrNull ?? r['trigger']} · เดือนนี้ส่ง ${asInt(r['monthSent'])} คน',
            onTap: () => list.form(context, title: 'แก้ไขกฎ', fields: _fields, initial: _initial(r), onSubmit: (v) async => api.patch('/api/broadcast-rules/${r['id']}', _body(v, r))),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  value: asBool(r['isActive']),
                  onChanged: (on) async {
                    if (on && !await confirm(context, title: 'เปิดกฎ ${r['name']}?', body: 'ระบบจะส่งข้อความหาลูกค้าจริงตามกฎนี้', ok: 'เปิด')) return;
                    final body = _body({..._initial(r), 'isActive': on}, r);
                    list.run('rule-${r['id']}', () async => api.patch('/api/broadcast-rules/${r['id']}', body));
                  },
                ),
                IconButton(
                  tooltip: 'ลบกฎ',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => list.confirmRun(context, 'rule-${r['id']}', () async => api.delete('/api/broadcast-rules/${r['id']}'), title: 'ลบกฎ ${r['name']}?', ok: 'ลบ'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
