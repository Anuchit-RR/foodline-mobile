import 'package:flutter/material.dart';
import 'package:foodline_core/foodline_core.dart';

import 'kit.dart';

const _roles = [('super_admin', 'ผู้ดูแลระบบ'), ('store_admin', 'เจ้าของร้าน'), ('store_staff', 'พนักงานร้าน')];
const _permissions = [
  ('dashboard', 'แดชบอร์ด'),
  ('stores', 'ร้านค้า'),
  ('menus', 'เมนู'),
  ('categories', 'หมวดหมู่เมนู'),
  ('option_groups', 'กลุ่มตัวเลือก'),
  ('orders', 'คำสั่งซื้อ'),
  ('sessions', 'โต๊ะ & บิล'),
  ('tables', 'โต๊ะ'),
  ('reviews', 'รีวิว'),
  ('promotions', 'โปรโมชั่น'),
  ('loyalty', 'สมาชิก & แต้ม'),
  ('users', 'ผู้ใช้งานระบบ'),
  ('riders', 'ไรเดอร์'),
  ('delivery_zones', 'โซนจัดส่ง'),
  ('attendance', 'เวลาทำงาน'),
  ('kiosk', 'เครื่องลงเวลา'),
  ('inventory', 'สต๊อกสินค้า'),
  ('audit_log', 'บันทึกการใช้งาน'),
  ('finance', 'การเงิน: ดูรายงาน'),
  ('finance_edit', 'การเงิน: บันทึกรายการ'),
  ('finance_admin', 'การเงิน: ผู้จัดการ'),
];

class UsersPage extends StatelessWidget {
  const UsersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    List<F> fields(List<Json> stores, {required bool isNew}) => [
      if (isNew) const F('email', 'อีเมล', required: true),
      const F('displayName', 'ชื่อที่แสดง'),
      F('password', isNew ? 'รหัสผ่าน (อย่างน้อย 6 ตัว)' : 'รหัสผ่านใหม่ (เว้นว่าง = คงเดิม)', type: FType.password, required: isNew),
      const F('role', 'บทบาท', type: FType.choice, required: true, initial: 'store_staff', options: _roles),
      F('storeIds', 'ร้านที่ดูแล', type: FType.multi, options: [for (final s in stores) (asInt(s['id']), asString(s['name']))], visible: (v) => v['role'] != 'super_admin'),
      const F('navPermissions', 'สิทธิ์เมนู', type: FType.multi, options: _permissions),
      if (!isNew) const F('isActive', 'เปิดใช้งานบัญชี', type: FType.toggle),
    ];
    Json body(Json v) => {...v, 'storeIds': v['storeIds'] ?? const []}..removeWhere((k, value) => k == 'password' && value == null);

    return DataPage<({List<Json> users, List<Json> stores})>(
      title: 'ผู้ใช้งานระบบ',
      load: () async => (users: await getList(api, '/api/admin/users'), stores: await getList(api, '/api/stores')),
      addLabel: 'เพิ่มผู้ใช้',
      onAdd: (context, list, data) => list.form(context, title: 'เพิ่มผู้ใช้', fields: fields(data?.stores ?? const [], isNew: true), onSubmit: (v) async => api.post('/api/admin/users', body(v))),
      children: (context, data, list) => [
        for (final u in data.users)
          Row2(
            leading: const IconBadge(Icons.manage_accounts),
            title: asStringOrNull(u['displayName']) ?? asString(u['email']),
            pill: asBool(u['isActive'], true) ? null : 'ปิดใช้',
            subtitle: '${asString(u['email'])}\n${_roles.where((r) => r.$1 == u['role']).map((r) => r.$2).firstOrNull ?? u['role']}',
            onTap: () => list.form(context, title: 'แก้ไขผู้ใช้', fields: fields(data.stores, isNew: false), initial: u, onSubmit: (v) async => api.patch('/api/admin/users/${u['id']}', body(v))),
            trailing: IconButton(
              tooltip: 'ลบผู้ใช้',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => list.confirmRun(context, 'user-${u['id']}', () async => api.delete('/api/admin/users/${u['id']}'), title: 'ลบบัญชี ${u['email']}?', ok: 'ลบ'),
            ),
          ),
      ],
    );
  }
}

class AuditLogPage extends StatelessWidget {
  const AuditLogPage({super.key, required this.shopId});
  final int shopId;

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    return PagedPage<Json>(
      title: 'บันทึกการใช้งาน',
      load: (cursor, q) async {
        final page = cursor as int? ?? 1;
        final data = asJson(await api.get('/api/audit-log', query: {'storeId': shopId, 'page': page, if (q.isNotEmpty) 'q': q}));
        final more = page * asInt(data['pageSize'], 50) < asInt(data['total']);
        return (items: asJsonList(data['logs']), next: more ? page + 1 : null);
      },
      empty: const Empty('ยังไม่มีบันทึก'),
      itemBuilder: (context, l, list) => Row2(
        title: '${asString(l['action'])}${l['entityLabel'] == null ? '' : ' · ${l['entityLabel']}'}',
        subtitle: '${asStringOrNull(l['actorLabel']) ?? asString(l['actorType'])} · ${thaiDate(l['createdAt'])} ${asDate(l['createdAt']) == null ? '' : clock(asDate(l['createdAt'])!)}',
      ),
    );
  }
}

const _segmentNames = {
  'Champion': 'ลูกค้าชั้นยอด',
  'Loyal': 'ลูกค้าประจำ',
  'Potential Loyalist': 'มีแววเป็นประจำ',
  'Big Spender': 'จ่ายหนัก',
  'At Risk': 'เสี่ยงหาย',
  'New Customer': 'ลูกค้าใหม่',
  'About to Lapse': 'ใกล้จะหาย',
  'Lapsed': 'หายไปแล้ว',
};

/// Who the customers are (web dashboard: RFM analysis).
class CustomerInsightPage extends StatefulWidget {
  const CustomerInsightPage({super.key, required this.shopId});
  final int shopId;

  @override
  State<CustomerInsightPage> createState() => _CustomerInsightPageState();
}

class _CustomerInsightPageState extends State<CustomerInsightPage> {
  int _days = 90;

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    return DataPage<Json>(
      key: ValueKey(_days),
      title: 'วิเคราะห์ลูกค้า',
      load: () async {
        final now = DateTime.now().toUtc();
        return asJson(
          await api.get(
            '/api/dashboard/rfm',
            query: {
              'storeId': widget.shopId,
              'from': now.subtract(Duration(days: _days)).toIso8601String(),
              'to': now.toIso8601String(),
            },
          ),
        );
      },
      children: (context, data, list) {
        final summary = asJson(data['summary']);
        final insight = asJson(data['insight']);
        return [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 30, label: Text('30 วัน')),
                ButtonSegment(value: 90, label: Text('90 วัน')),
                ButtonSegment(value: 365, label: Text('1 ปี')),
              ],
              selected: {_days},
              onSelectionChanged: (s) => setState(() => _days = s.first),
            ),
          ),
          Metric('ลูกค้า', '${asInt(summary['totalCustomers'])} คน'),
          Metric('ซื้อเฉลี่ยคนละ', baht((summary['avgMonetary'] as num? ?? 0).round())),
          Metric('ความถี่เฉลี่ย', '${(summary['avgFrequency'] as num? ?? 0).toStringAsFixed(1)} ครั้ง'),
          if (asStringOrNull(insight['summary']) != null)
            Card(
              child: Padding(padding: const EdgeInsets.all(16), child: Text([asString(insight['summary']), for (final a in insight['actions'] as List? ?? const []) '• $a'].join('\n'))),
            ),
          const SectionTitle('กลุ่มลูกค้า'),
          for (final s in asJsonList(data['segments']))
            Row2(
              title: _segmentNames[s['segment']] ?? asString(s['segment']),
              subtitle: '${asInt(s['count'])} คน · ยอดซื้อ ${baht((s['sales'] as num? ?? 0).round())}',
              trailing: Text('${(s['pctSales'] as num? ?? 0).toStringAsFixed(0)}%'),
            ),
        ];
      },
    );
  }
}
