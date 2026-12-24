import 'package:flutter/material.dart';
import 'package:foodline_core/foodline_core.dart';

import 'kit.dart';

const _status = {'pending_review': 'รออนุมัติ', 'active': 'ใช้งาน', 'suspended': 'ระงับ', 'rejected': 'ไม่ผ่าน'};

class RidersPage extends StatelessWidget {
  const RidersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    return DataPage<List<Json>>(
      title: 'ไรเดอร์',
      load: () => getList(api, '/api/riders'),
      children: (context, riders, list) {
        final sorted = [...riders]..sort((a, b) => (a['status'] == 'pending_review' ? 0 : 1).compareTo(b['status'] == 'pending_review' ? 0 : 1));
        void set(Json r, Json change) => list.run('rider-${r['id']}', () async => api.patch('/api/riders/${r['id']}', change));
        return [
          if (riders.isEmpty) const Empty('ยังไม่มีไรเดอร์สมัคร'),
          for (final r in sorted)
            Row2(
              leading: IconBadge(Icons.delivery_dining, color: asBool(r['isOnline']) ? Brand.of(context).success : null),
              title: asString(r['displayName']),
              pill: _status[r['status']] ?? asString(r['status']),
              pillColor: r['status'] == 'active' ? Brand.of(context).success : Brand.of(context).warning,
              subtitle: [
                asStringOrNull(r['phone']),
                asStringOrNull(r['vehicleInfo']),
                [for (final z in asJsonList(r['zones'])) asString(asJson(z['zone'])['name'])].join(', '),
                'ส่งแล้ว ${asInt(asJson(r['_count'])['jobs'])} งาน · ${baht(asInt(r['totalDeliveryFee']))}',
                asStringOrNull(r['suspendedReason']),
              ].where((s) => s != null && s.isNotEmpty).join('\n'),
              trailing: PopupMenuButton<String>(
                onSelected: (action) async {
                  if (action == 'call') {
                    await openUrl('tel:${r['phone']}');
                  } else if (action == 'active') {
                    set(r, {'status': 'active'});
                  } else {
                    final reason = await askText(context, title: action == 'suspended' ? 'เหตุผลที่ระงับ' : 'เหตุผลที่ไม่อนุมัติ', ok: 'ยืนยัน');
                    if (reason != null) set(r, {'status': action, 'suspendedReason': reason});
                  }
                },
                itemBuilder: (_) => [
                  if (r['phone'] != null) const PopupMenuItem(value: 'call', child: Text('โทร')),
                  if (r['status'] != 'active') PopupMenuItem(value: 'active', child: Text(r['status'] == 'pending_review' ? 'อนุมัติ' : 'เปิดใช้อีกครั้ง')),
                  if (r['status'] == 'active') const PopupMenuItem(value: 'suspended', child: Text('ระงับ')),
                  if (r['status'] == 'pending_review') const PopupMenuItem(value: 'rejected', child: Text('ไม่อนุมัติ')),
                ],
              ),
            ),
        ];
      },
    );
  }
}

const _job = {
  'broadcasting': 'กำลังหาไรเดอร์',
  'claimed': 'รับงานแล้ว',
  'arrived_at_store': 'ถึงร้าน',
  'picked_up': 'กำลังส่ง',
  'delivered': 'ส่งสำเร็จ',
  'expired': 'ไม่มีคนรับ',
  'cancelled': 'ยกเลิก',
};

class DeliveryJobsPage extends StatelessWidget {
  const DeliveryJobsPage({super.key, required this.shopId});
  final int shopId;

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    return PagedPage<Json>(
      title: 'ประวัติงานจัดส่ง',
      load: (before, _) async {
        final jobs = await getList(api, '/api/delivery-jobs', query: {'storeId': shopId, 'limit': _page, 'before': ?before});
        return (items: jobs, next: jobs.length < _page ? null : asInt(jobs.last['id']));
      },
      matches: (j, q) => matchesSearch(q, ['#${asInt(asJson(j['order'])['id'])}', _job[j['status']], asStringOrNull(asJson(j['rider'])['displayName']), asStringOrNull(asJson(j['order'])['address'])]),
      empty: const Empty('ยังไม่มีงานจัดส่ง'),
      itemBuilder: (context, j, list) => Row2(
        title: 'ออเดอร์ #${asInt(asJson(j['order'])['id'])}',
        pill: _job[j['status']] ?? asString(j['status']),
        pillColor: j['status'] == 'delivered' ? Brand.of(context).success : Brand.of(context).warning,
        subtitle: [thaiDate(j['createdAt']), asStringOrNull(asJson(j['rider'])['displayName']), asStringOrNull(asJson(j['order'])['address'])].whereType<String>().join(' · '),
        trailing: const ['broadcasting', 'expired'].contains(j['status'])
            ? IconButton(
                tooltip: 'เรียกไรเดอร์อีกครั้ง',
                icon: const Icon(Icons.campaign),
                onPressed: () => list.run('job-${j['id']}', () async => api.patch('/api/delivery-jobs/${j['id']}', {'action': 'rebroadcast'})),
              )
            : null,
      ),
    );
  }

  static const _page = 30;
}

class ZonesPage extends StatelessWidget {
  const ZonesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    List<F> fields(List<Json> stores, {bool link = false}) => [
      const F('name', 'ชื่อโซน', required: true),
      const F('baseFee', 'ค่าส่ง (บาท)', type: FType.integer, required: true),
      const F('sortOrder', 'ลำดับ', type: FType.integer, initial: 0),
      const F('isActive', 'เปิดใช้', type: FType.toggle, initial: true),
      if (link) F('storeIds', 'ร้านที่อยู่ในโซนนี้', type: FType.multi, options: [for (final s in stores) (asInt(s['id']), asString(s['name']))]),
    ];
    return DataPage<({List<Json> zones, List<Json> stores})>(
      title: 'โซนจัดส่ง',
      load: () async => (zones: await getList(api, '/api/delivery-zones'), stores: await getList(api, '/api/stores')),
      addLabel: 'เพิ่มโซน',
      onAdd: (context, list, data) => list.form(context, title: 'เพิ่มโซน', fields: fields(const []), onSubmit: (v) async => api.post('/api/delivery-zones', {...v, 'sortOrder': v['sortOrder'] ?? 0})),
      children: (context, data, list) => [
        if (data.zones.isEmpty) const Empty('ยังไม่มีโซน'),
        for (final z in data.zones)
          Row2(
            title: asString(z['name']),
            pill: asBool(z['isActive'], true) ? null : 'ปิด',
            subtitle: 'ค่าส่ง ${baht(asInt(z['baseFee']))} · ${asJsonList(z['storeLinks']).length} ร้าน',
            onTap: () => list.form(
              context,
              title: 'แก้ไขโซน',
              fields: fields(data.stores, link: true),
              initial: {
                ...z,
                'storeIds': [for (final l in asJsonList(z['storeLinks'])) asInt(l['storeId'])],
              },
              onSubmit: (v) async => api.patch('/api/delivery-zones/${z['id']}', {...v, 'sortOrder': v['sortOrder'] ?? 0}),
            ),
            trailing: IconButton(
              tooltip: 'ลบโซน',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => list.confirmRun(context, 'zone-${z['id']}', () async => api.delete('/api/delivery-zones/${z['id']}'), title: 'ลบโซน ${z['name']}?', ok: 'ลบ'),
            ),
          ),
      ],
    );
  }
}

class ReviewsPage extends StatelessWidget {
  const ReviewsPage({super.key, required this.shopId});
  final int shopId;

  static const _size = 30;

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    return PagedPage<Json>(
      title: 'รีวิว',
      matches: (r, q) => matchesSearch(q, [r['comment'], asJson(r['user'])['displayName'], asJson(r['order'])['id']]),
      load: (cursor, _) async {
        final reviews = await getList(api, '/api/reviews', query: {'storeId': shopId, 'take': _size, 'before': ?cursor});
        return (items: reviews, next: reviews.length < _size ? null : reviews.last['createdAt']);
      },
      empty: const Empty('ยังไม่มีรีวิว'),
      itemBuilder: (context, r, list) => Row2(
        title: '★' * asInt(r['rating']),
        pill: asInt(r['rating']) <= 2 ? 'ควรติดตาม' : null,
        pillColor: Brand.of(context).warning,
        subtitle: [
          asStringOrNull(r['comment']),
          '${asStringOrNull(asJson(r['user'])['displayName']) ?? 'ลูกค้า'} · ออเดอร์ #${asInt(asJson(r['order'])['id'])} · ${thaiDate(r['createdAt'])}',
        ].whereType<String>().join('\n'),
      ),
    );
  }
}
