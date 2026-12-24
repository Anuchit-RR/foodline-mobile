import 'package:flutter/material.dart';
import 'package:foodline_core/foodline_core.dart';

import 'kit.dart';

String? _iso(Object? v) => v as String?;

Future<List<Json>> _tiers(ApiClient api, int shopId) => getList(api, '/api/loyalty/$shopId', key: 'tiers');

List<(Object?, String)> _tierOptions(List<Json> tiers) => [for (final t in tiers) (asInt(t['id']), asString(t['name']))];

/// The on/off switch and delete button shared by coupons, promotions and rewards.
Widget _controls(BuildContext context, ListActions list, ApiClient api, String path, Json row, String name) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    Switch(value: asBool(row['isActive'], true), onChanged: (v) => list.run(path, () async => api.patch(path, {'isActive': v}))),
    IconButton(
      tooltip: 'ลบ $name',
      icon: const Icon(Icons.delete_outline),
      onPressed: () => list.confirmRun(context, path, () async => api.delete(path), title: 'ลบ $name?', ok: 'ลบ'),
    ),
  ],
);

String _period(Json row) => row['startAt'] == null && row['endAt'] == null ? 'ไม่จำกัดเวลา' : '${thaiDate(row['startAt'])} – ${thaiDate(row['endAt'])}';

class CouponsPage extends StatelessWidget {
  const CouponsPage({super.key, required this.shopId});
  final int shopId;

  List<F> _fields(List<Json> tiers) => [
    const F('code', 'โค้ด', required: true, hint: 'A-Z 0-9 - _'),
    const F('description', 'คำอธิบาย'),
    const F('discountType', 'ประเภทส่วนลด', type: FType.choice, required: true, initial: 'fixed', options: [('fixed', 'บาท'), ('percent', 'เปอร์เซ็นต์')]),
    const F('value', 'มูลค่าส่วนลด', type: FType.integer, required: true),
    const F('minSpend', 'ยอดขั้นต่ำ (บาท)', type: FType.integer, initial: 0),
    const F('maxDiscount', 'ลดสูงสุด (บาท)', type: FType.integer),
    const F('usageLimitTotal', 'ใช้ได้ทั้งหมดกี่ครั้ง', type: FType.integer, hint: 'เว้นว่าง = ไม่จำกัด'),
    const F('usageLimitPerUser', 'ต่อลูกค้ากี่ครั้ง', type: FType.integer),
    F('eligibleTierIds', 'เฉพาะระดับสมาชิก', type: FType.multi, options: _tierOptions(tiers), hint: 'ไม่เลือก = ทุกคน'),
    const F('startAt', 'เริ่ม', type: FType.dateTime),
    const F('endAt', 'สิ้นสุด', type: FType.dateTime),
    const F('isPublic', 'แสดงให้ลูกค้าเห็น', type: FType.toggle, initial: true),
    const F('isActive', 'เปิดใช้', type: FType.toggle, initial: true),
  ];

  Json _body(Json v) => {...v, 'minSpend': v['minSpend'] ?? 0, 'startAt': _iso(v['startAt']), 'endAt': _iso(v['endAt'])};

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    return DataPage<({List<Json> coupons, List<Json> tiers})>(
      title: 'คูปอง',
      load: () async => (coupons: await getList(api, '/api/coupons', query: {'storeId': shopId}), tiers: await _tiers(api, shopId)),
      addLabel: 'สร้างคูปอง',
      onAdd: (context, list, data) =>
          list.form(context, title: 'สร้างคูปอง', fields: _fields(data?.tiers ?? const []), onSubmit: (v) async => api.post('/api/coupons', {..._body(v), 'storeId': shopId})),
      children: (context, data, list) => [
        if (data.coupons.isEmpty) const Empty('ยังไม่มีคูปอง'),
        for (final c in data.coupons)
          Row2(
            leading: const IconBadge(Icons.confirmation_number),
            title: asString(c['code']),
            subtitle: [
              c['discountType'] == 'percent' ? 'ลด ${asInt(c['value'])}%' : 'ลด ${baht(asInt(c['value']))}',
              if (asInt(c['minSpend']) > 0) 'ขั้นต่ำ ${baht(asInt(c['minSpend']))}',
              'ใช้แล้ว ${asInt(asJson(c['_count'])['redemptions'])} ครั้ง',
              _period(c),
            ].join(' · '),
            trailing: _controls(context, list, api, '/api/coupons/${c['id']}', c, asString(c['code'])),
            onTap: () => list.form(context, title: 'แก้ไขคูปอง', fields: _fields(data.tiers), initial: c, onSubmit: (v) async => api.patch('/api/coupons/${c['id']}', _body(v))),
          ),
      ],
    );
  }
}

const _promoTypes = [
  ('percent_off', 'ลดเป็นเปอร์เซ็นต์'),
  ('fixed_off', 'ลดเป็นบาท'),
  ('buy_x_get_y', 'ซื้อ X แถม Y'),
  ('threshold_free_delivery', 'ส่งฟรีเมื่อถึงยอด'),
  ('stamp_card', 'บัตรสะสมแสตมป์'),
];
const _ruleKeys = ['buyQty', 'getQty', 'percent', 'maxDiscount', 'amount', 'minSpend', 'threshold', 'stampGoal', 'stampPer'];

class PromotionsPage extends StatelessWidget {
  const PromotionsPage({super.key, required this.shopId});
  final int shopId;

  List<F> _fields(List<Json> menus, List<Json> tiers) {
    bool Function(Map<String, Object?>) when(List<String> types) =>
        (v) => types.contains(v['type']);
    return [
      const F('name', 'ชื่อโปรโมชั่น', required: true),
      const F('description', 'คำอธิบาย', type: FType.multiline),
      const F('type', 'ประเภท', type: FType.choice, required: true, initial: 'percent_off', options: _promoTypes),
      F('percent', 'ลดกี่ %', type: FType.decimal, required: true, visible: when(['percent_off'])),
      F('maxDiscount', 'ลดสูงสุด (บาท)', type: FType.integer, visible: when(['percent_off'])),
      F('amount', 'ลดกี่บาท', type: FType.integer, required: true, visible: when(['fixed_off'])),
      F('minSpend', 'ยอดขั้นต่ำ (บาท)', type: FType.integer, visible: when(['percent_off', 'fixed_off'])),
      F('buyQty', 'ซื้อกี่ชิ้น', type: FType.integer, required: true, initial: 3, visible: when(['buy_x_get_y'])),
      F('getQty', 'แถมกี่ชิ้น', type: FType.integer, required: true, initial: 1, visible: when(['buy_x_get_y'])),
      F('threshold', 'ยอดที่ได้ส่งฟรี (บาท)', type: FType.integer, required: true, visible: when(['threshold_free_delivery'])),
      F('stampGoal', 'สะสมครบ (ดวง)', type: FType.integer, required: true, initial: 10, visible: when(['stamp_card'])),
      F('stampPer', 'ได้แสตมป์ต่อ', type: FType.choice, initial: 'order', options: const [('order', 'ออเดอร์'), ('item', 'ชิ้น')], visible: when(['stamp_card'])),
      F(
        'rewardKind',
        'รางวัลเมื่อครบ',
        type: FType.choice,
        required: true,
        initial: 'discount_fixed',
        options: const [('discount_fixed', 'ส่วนลด (บาท)'), ('free_item', 'เมนูฟรี')],
        visible: when(['stamp_card']),
      ),
      F('rewardAmount', 'ส่วนลดรางวัล (บาท)', type: FType.integer, required: true, visible: (v) => v['type'] == 'stamp_card' && v['rewardKind'] == 'discount_fixed'),
      F(
        'rewardMenuId',
        'เมนูที่แจก',
        type: FType.choice,
        required: true,
        options: [for (final m in menus) (asInt(m['id']), asString(m['name']))],
        visible: (v) => v['type'] == 'stamp_card' && v['rewardKind'] == 'free_item',
      ),
      const F('scope', 'ใช้กับ', type: FType.choice, required: true, initial: 'all_menus', options: [('all_menus', 'ทุกเมนู'), ('selected_menus', 'เฉพาะเมนูที่เลือก')]),
      F('menuIds', 'เมนูที่ร่วมรายการ', type: FType.multi, options: [for (final m in menus) (asInt(m['id']), asString(m['name']))], visible: (v) => v['scope'] == 'selected_menus'),
      F('eligibleTierIds', 'เฉพาะระดับสมาชิก', type: FType.multi, options: _tierOptions(tiers), hint: 'ไม่เลือก = ทุกคน'),
      const F('startAt', 'เริ่ม', type: FType.dateTime),
      const F('endAt', 'สิ้นสุด', type: FType.dateTime),
      const F('usageLimitTotal', 'ใช้ได้ทั้งหมดกี่ครั้ง', type: FType.integer),
      const F('usageLimitPerUser', 'ต่อลูกค้ากี่ครั้ง', type: FType.integer),
      const F('priority', 'ลำดับความสำคัญ', type: FType.integer, initial: 0),
      const F('stackable', 'ใช้ร่วมกับโปรอื่นได้', type: FType.toggle),
      const F('isActive', 'เปิดใช้', type: FType.toggle, initial: true),
    ];
  }

  Json _body(Json v) => {
    for (final e in v.entries)
      if (!_ruleKeys.contains(e.key) && !e.key.startsWith('reward')) e.key: e.value,
    'ruleJson': {
      for (final k in _ruleKeys)
        if (v[k] != null) k: v[k],
    },
    'rewardJson': v['type'] != 'stamp_card'
        ? null
        : {
            'kind': v['rewardKind'],
            if (v['rewardKind'] == 'free_item') ...{'menuId': v['rewardMenuId'], 'qty': 1} else 'amount': v['rewardAmount'],
          },
    'priority': v['priority'] ?? 0,
    'menuIds': v['menuIds'] ?? const [],
  };

  Json _initial(Json p) => {
    ...p,
    ...asJson(p['ruleJson']),
    'rewardKind': asJson(p['rewardJson'])['kind'],
    'rewardAmount': asJson(p['rewardJson'])['amount'],
    'rewardMenuId': asJson(p['rewardJson'])['menuId'],
    'menuIds': [for (final m in asJsonList(p['menus'])) asInt(m['menuId'])],
  };

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    return DataPage<({List<Json> promos, List<Json> menus, List<Json> tiers})>(
      title: 'โปรโมชั่น',
      load: () async =>
          (promos: await getList(api, '/api/promotions', query: {'storeId': shopId}), menus: await getList(api, '/api/menus', query: {'storeId': shopId}), tiers: await _tiers(api, shopId)),
      addLabel: 'สร้างโปร',
      onAdd: (context, list, data) => list.form(
        context,
        title: 'สร้างโปรโมชั่น',
        fields: _fields(data?.menus ?? const [], data?.tiers ?? const []),
        onSubmit: (v) async => api.post('/api/promotions', {..._body(v), 'storeId': shopId}),
      ),
      children: (context, data, list) => [
        if (data.promos.isEmpty) const Empty('ยังไม่มีโปรโมชั่น'),
        for (final p in data.promos)
          Row2(
            leading: const IconBadge(Icons.local_offer),
            title: asString(p['name']),
            subtitle: [
              _promoTypes.where((t) => t.$1 == p['type']).map((t) => t.$2).firstOrNull ?? asString(p['type']),
              'ใช้แล้ว ${asInt(asJson(p['_count'])['redemptions'])} ครั้ง',
              _period(p),
            ].join(' · '),
            trailing: _controls(context, list, api, '/api/promotions/${p['id']}', p, asString(p['name'])),
            onTap: () =>
                list.form(context, title: 'แก้ไขโปรโมชั่น', fields: _fields(data.menus, data.tiers), initial: _initial(p), onSubmit: (v) async => api.patch('/api/promotions/${p['id']}', _body(v))),
          ),
      ],
    );
  }
}

class LoyaltyPage extends StatelessWidget {
  const LoyaltyPage({super.key, required this.shopId});
  final int shopId;

  static const _tierFields = [
    F('name', 'ชื่อระดับ', required: true),
    F('minSpend', 'ยอดซื้อสะสมขั้นต่ำ (บาท)', type: FType.integer, initial: 0),
    F('multiplier', 'ตัวคูณแต้ม', type: FType.decimal, initial: 1),
    F('color', 'สี (รหัส เช่น #B58B2A)'),
  ];

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    Json tierBody(Json t, int i) => {
      if (t['id'] != null) 'id': t['id'],
      'name': t['name'],
      'minSpend': t['minSpend'] ?? 0,
      'multiplier': t['multiplier'] ?? 1,
      'color': t['color'],
      'benefitsJson': t['benefitsJson'],
      'sortOrder': i,
    };
    Future<void> saveTiers(List<Json> tiers) async => api.patch('/api/loyalty/$shopId', {
      'tiers': [for (var i = 0; i < tiers.length; i++) tierBody(tiers[i], i)],
    });

    return DataPage<Json>(
      title: 'สมาชิกและแต้ม',
      load: () async => asJson(await api.get('/api/loyalty/$shopId')),
      children: (context, data, list) {
        final program = asJson(data['program']);
        final tiers = asJsonList(data['tiers']);
        final point = asStringOrNull(program['pointName']) ?? 'แต้ม';
        return [
          Metric('สมาชิกทั้งหมด', '${asInt(data['memberCount'])} คน'),
          Row2(
            leading: const IconBadge(Icons.tune),
            title: 'ตั้งค่าระบบแต้ม',
            pill: asBool(program['isActive']) ? 'เปิดอยู่' : 'ปิดอยู่',
            pillColor: asBool(program['isActive']) ? Brand.of(context).success : Brand.of(context).warning,
            subtitle: '${program['pointsPerBaht'] ?? 1} $point ต่อ 1 บาท',
            onTap: () => list.form(
              context,
              title: 'ตั้งค่าระบบแต้ม',
              initial: program,
              fields: const [
                F('isActive', 'เปิดระบบสมาชิก', type: FType.toggle),
                F('pointName', 'ชื่อเรียกแต้ม', required: true, initial: 'แต้ม'),
                F('pointsPerBaht', 'ได้กี่แต้มต่อ 1 บาท', type: FType.decimal, required: true, initial: 1),
                F('redeemPointsRate', 'กี่แต้มแลกส่วนลด 1 บาท', type: FType.decimal, hint: 'เว้นว่าง = ปิดการแลกเป็นส่วนลด'),
                F('expiryMonths', 'แต้มหมดอายุใน (เดือน)', type: FType.integer),
                F('joinBonusPoints', 'แต้มแรกเข้า', type: FType.integer, initial: 0),
                F('referralEnabled', 'เปิดชวนเพื่อน', type: FType.toggle),
                F('referrerPoints', 'แต้มผู้ชวน', type: FType.integer, initial: 0),
                F('refereePoints', 'แต้มเพื่อนใหม่', type: FType.integer, initial: 0),
              ],
              onSubmit: (v) async =>
                  api.patch('/api/loyalty/$shopId', {...v, 'joinBonusPoints': v['joinBonusPoints'] ?? 0, 'referrerPoints': v['referrerPoints'] ?? 0, 'refereePoints': v['refereePoints'] ?? 0}),
            ),
          ),
          Row2(
            leading: const IconBadge(Icons.people),
            title: 'รายชื่อสมาชิก',
            onTap: () => openPage<void>(context, MembersPage(shopId: shopId)),
            trailing: const Icon(Icons.chevron_right),
          ),
          Row2(
            leading: const IconBadge(Icons.card_giftcard),
            title: 'ของรางวัลแลกแต้ม',
            onTap: () => openPage<void>(context, RewardsPage(shopId: shopId)),
            trailing: const Icon(Icons.chevron_right),
          ),
          Row2(
            leading: const IconBadge(Icons.qr_code_2),
            title: 'ให้แต้มยอดหน้าร้าน',
            subtitle: 'ใช้รหัสสมาชิกใต้ QR ของลูกค้า',
            onTap: () => list.form(
              context,
              title: 'ให้แต้มหน้าร้าน',
              save: 'ให้แต้ม',
              fields: const [
                F('qrCode', 'รหัสสมาชิก', required: true),
                F('amount', 'ยอดซื้อ (บาท)', type: FType.integer, required: true),
                F('note', 'หมายเหตุ'),
              ],
              onSubmit: (v) async => api.post('/api/loyalty/award', {...v, 'storeId': shopId}),
            ),
          ),
          SectionTitle(
            'ระดับสมาชิก',
            trailing: TextButton(
              onPressed: () => list.form(context, title: 'เพิ่มระดับ', fields: _tierFields, onSubmit: (v) async => saveTiers([...tiers, v])),
              child: const Text('เพิ่มระดับ'),
            ),
          ),
          for (final t in tiers)
            Row2(
              title: asString(t['name']),
              subtitle: 'ซื้อสะสม ${baht(asInt(t['minSpend']))} · แต้มคูณ ${t['multiplier']}',
              onTap: () => list.form(
                context,
                title: 'แก้ไขระดับ',
                fields: _tierFields,
                initial: t,
                onSubmit: (v) async => saveTiers([
                  for (final x in tiers) x['id'] == t['id'] ? {...x, ...v} : x,
                ]),
              ),
              trailing: IconButton(
                tooltip: 'ลบระดับ',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => list.confirmRun(
                  context,
                  'tier-${t['id']}',
                  () => saveTiers([
                    for (final x in tiers)
                      if (x['id'] != t['id']) x,
                  ]),
                  title: 'ลบระดับ ${t['name']}?',
                  body: 'โปรโมชั่นหรือคูปองที่ผูกกับระดับนี้จะไม่เจอระดับนี้อีก',
                  ok: 'ลบ',
                ),
              ),
            ),
        ];
      },
    );
  }
}

class MembersPage extends StatelessWidget {
  const MembersPage({super.key, required this.shopId});
  final int shopId;

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    return PagedPage<Json>(
      title: 'สมาชิก',
      load: (_, q) async => (items: await getList(api, '/api/loyalty/$shopId/members', query: {'take': 200, if (q.isNotEmpty) 'q': q}), next: null),
      empty: const Empty('ไม่พบสมาชิก'),
      itemBuilder: (context, m, list) => Row2(
        leading: const IconBadge(Icons.person),
        title: asString(m['displayName'], 'ลูกค้า'),
        pill: asStringOrNull(m['tier']),
        pillColor: Brand.of(context).gold,
        subtitle: '${asInt(m['pointsBalance'])} แต้ม · ซื้อสะสม ${baht(asInt(m['lifetimeSpent']))}',
        trailing: const Icon(Icons.exposure),
        onTap: () => list.form(
          context,
          title: 'ปรับแต้ม ${asString(m['displayName'])}',
          save: 'ปรับแต้ม',
          fields: const [
            F('points', 'จำนวนแต้ม', type: FType.integer, required: true, hint: 'ใส่ลบเพื่อหักแต้ม'),
            F('note', 'เหตุผล', required: true),
          ],
          onSubmit: (v) async => api.post('/api/loyalty/adjust', {...v, 'membershipId': m['membershipId']}),
        ),
      ),
    );
  }
}

class RewardsPage extends StatelessWidget {
  const RewardsPage({super.key, required this.shopId});
  final int shopId;

  List<F> _fields(List<Json> menus) => [
    const F('name', 'ชื่อของรางวัล', required: true),
    const F('description', 'รายละเอียด', type: FType.multiline),
    const F('imageUrl', 'รูป', type: FType.image),
    const F('pointsCost', 'ใช้กี่แต้ม', type: FType.integer, required: true),
    const F(
      'kind',
      'รางวัลคือ',
      type: FType.choice,
      required: true,
      initial: 'discount_fixed',
      options: [('discount_fixed', 'ส่วนลดบาท'), ('discount_percent', 'ส่วนลด %'), ('free_item', 'เมนูฟรี'), ('free_delivery', 'ส่งฟรี')],
    ),
    F('amount', 'ส่วนลด (บาท)', type: FType.integer, required: true, visible: (v) => v['kind'] == 'discount_fixed'),
    F('percent', 'ส่วนลด (%)', type: FType.decimal, required: true, visible: (v) => v['kind'] == 'discount_percent'),
    F('maxDiscount', 'ลดสูงสุด (บาท)', type: FType.integer, visible: (v) => v['kind'] == 'discount_percent'),
    F('menuId', 'เมนูที่แจก', type: FType.choice, required: true, options: [for (final m in menus) (asInt(m['id']), asString(m['name']))], visible: (v) => v['kind'] == 'free_item'),
    const F('stock', 'จำนวนคงเหลือ', type: FType.integer, hint: 'เว้นว่าง = ไม่จำกัด'),
    const F('expiresInDays', 'คูปองหมดอายุใน (วัน)', type: FType.integer),
    const F('sortOrder', 'ลำดับ', type: FType.integer, initial: 0),
    const F('isActive', 'เปิดให้แลก', type: FType.toggle, initial: true),
  ];

  Json _body(Json v) {
    const rewardKeys = ['kind', 'amount', 'percent', 'maxDiscount', 'menuId'];
    return {
      for (final e in v.entries)
        if (!rewardKeys.contains(e.key)) e.key: e.value,
      'rewardJson': {
        for (final k in rewardKeys)
          if (v[k] != null) k: v[k],
        if (v['kind'] == 'free_item') 'qty': 1,
      },
      'sortOrder': v['sortOrder'] ?? 0,
    };
  }

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    return DataPage<({List<Json> items, List<Json> menus})>(
      title: 'ของรางวัล',
      load: () async => (items: await getList(api, '/api/loyalty/catalog', query: {'storeId': shopId}), menus: await getList(api, '/api/menus', query: {'storeId': shopId})),
      addLabel: 'เพิ่มรางวัล',
      onAdd: (context, list, data) =>
          list.form(context, title: 'เพิ่มรางวัล', fields: _fields(data?.menus ?? const []), onSubmit: (v) async => api.post('/api/loyalty/catalog', {..._body(v), 'storeId': shopId})),
      children: (context, data, list) => [
        if (data.items.isEmpty) const Empty('ยังไม่มีของรางวัล'),
        for (final r in data.items)
          Row2(
            leading: const IconBadge(Icons.card_giftcard),
            title: asString(r['name']),
            subtitle: '${asInt(r['pointsCost'])} แต้ม${r['stock'] == null ? '' : ' · เหลือ ${asInt(r['stock'])}'}',
            trailing: _controls(context, list, api, '/api/loyalty/catalog/${r['id']}', r, asString(r['name'])),
            onTap: () => list.form(
              context,
              title: 'แก้ไขรางวัล',
              fields: _fields(data.menus),
              initial: {...r, ...asJson(r['rewardJson'])},
              onSubmit: (v) async => api.patch('/api/loyalty/catalog/${r['id']}', _body(v)),
            ),
          ),
      ],
    );
  }
}
