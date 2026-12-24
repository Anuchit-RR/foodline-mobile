import 'package:flutter/material.dart';
import 'package:foodline_core/foodline_core.dart';

import 'kit.dart';

const _itemFields = [
  F('name', 'ชื่อวัตถุดิบ', required: true),
  F('unit', 'หน่วย', required: true, hint: 'เช่น กก. ถุง ขวด'),
  F('category', 'หมวด'),
  F('minStock', 'เตือนเมื่อเหลือไม่เกิน', type: FType.decimal),
  F('note', 'หมายเหตุ'),
];
const _moves = {'in': 'รับเข้า', 'out': 'เบิกออก', 'adjustment': 'ปรับยอด'};

class StockPage extends StatelessWidget {
  const StockPage({super.key, required this.shopId});
  final int shopId;

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    return DataPage<List<Json>>(
      title: 'สต๊อกวัตถุดิบ',
      load: () => getList(api, '/api/stock-items', query: {'storeId': shopId, 'includeInactive': 1}),
      addLabel: 'เพิ่มรายการ',
      onAdd: (context, list, _) => list.form(context, title: 'เพิ่มวัตถุดิบ', fields: _itemFields, onSubmit: (v) async => api.post('/api/stock-items', {...v, 'storeId': shopId})),
      actions: (context, list) => [
        IconButton(
          tooltip: 'ประวัติเคลื่อนไหว',
          icon: const Icon(Icons.history),
          onPressed: () => openPage<void>(context, StockHistoryPage(shopId: shopId)),
        ),
      ],
      children: (context, items, list) {
        final low = items.where((i) => asBool(i['lowStock'])).length;
        return [
          if (low > 0) Metric('ใกล้หมด', '$low รายการ', color: Brand.of(context).warning),
          if (items.isEmpty) const Empty('ยังไม่มีวัตถุดิบ'),
          for (final item in items)
            Row2(
              title: asString(item['name']),
              pill: !asBool(item['isActive'], true) ? 'ปิดใช้' : (asBool(item['lowStock']) ? 'ใกล้หมด' : null),
              pillColor: Brand.of(context).warning,
              subtitle: 'คงเหลือ ${item['currentQty']} ${item['unit']}',
              onTap: () => list.form(
                context,
                title: 'เคลื่อนไหว ${item['name']}',
                intro: 'คงเหลือ ${item['currentQty']} ${item['unit']}',
                fields: const [
                  F('type', 'ประเภท', type: FType.choice, required: true, initial: 'in', options: [('in', 'รับเข้า'), ('out', 'เบิกออก'), ('adjustment', 'ปรับยอด (+/-)')]),
                  F('quantity', 'จำนวน', type: FType.decimal, required: true),
                  F('note', 'หมายเหตุ'),
                ],
                onSubmit: (v) async => api.post('/api/stock-movements', {...v, 'storeId': shopId, 'itemId': item['id']}),
              ),
              trailing: PopupMenuButton<String>(
                onSelected: (action) {
                  final path = '/api/stock-items/${item['id']}';
                  if (action == 'edit') {
                    list.form(
                      context,
                      title: 'แก้ไขวัตถุดิบ',
                      fields: [
                        ..._itemFields,
                        const F('isActive', 'ใช้งาน', type: FType.toggle),
                      ],
                      initial: item,
                      onSubmit: (v) async => api.patch(path, v),
                    );
                  } else {
                    list.confirmRun(context, path, () async => api.delete(path), title: 'ลบ ${item['name']}?', body: 'ถ้ามีประวัติ ระบบจะปิดใช้แทนการลบ', ok: 'ลบ');
                  }
                },
                itemBuilder: (_) => const [PopupMenuItem(value: 'edit', child: Text('แก้ไข')), PopupMenuItem(value: 'delete', child: Text('ลบ'))],
              ),
            ),
        ];
      },
    );
  }
}

class StockHistoryPage extends StatelessWidget {
  const StockHistoryPage({super.key, required this.shopId});
  final int shopId;

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    return DataPage<List<Json>>(
      title: 'ประวัติสต๊อก',
      load: () => getList(api, '/api/stock-movements', query: {'storeId': shopId}),
      children: (context, moves, list) => [
        if (moves.isEmpty) const Empty('ยังไม่มีการเคลื่อนไหว'),
        for (final m in moves)
          Row2(
            title: asString(asJson(m['item'])['name']),
            pill: _moves[m['type']] ?? asString(m['type']),
            subtitle: ['${m['quantity']} ${asString(asJson(m['item'])['unit'])} · ${dayAndClock(asDate(m['createdAt']) ?? DateTime.now())}', asStringOrNull(m['note'])].whereType<String>().join('\n'),
          ),
      ],
    );
  }
}
