import 'package:flutter/material.dart';
import 'package:foodline_core/foodline_core.dart';

import 'kit.dart';

/// Sales over a chosen range (web: the dashboard). Cancelled orders are left out.
class SalesPage extends StatefulWidget {
  const SalesPage({super.key, required this.shopId});
  final int shopId;

  @override
  State<SalesPage> createState() => _SalesPageState();
}

class _SalesPageState extends State<SalesPage> {
  late DateTimeRange _range = _last(7);

  static DateTimeRange _last(int days) {
    final today = DateUtils.dateOnly(DateTime.now());
    return DateTimeRange(
      start: today.subtract(Duration(days: days - 1)),
      end: today,
    );
  }

  Future<void> _pick() async {
    final picked = await showDateRangePicker(context: context, firstDate: DateTime(2020), lastDate: DateTime.now(), initialDateRange: _range);
    if (picked != null) setState(() => _range = picked);
  }

  @override
  Widget build(BuildContext context) {
    final from = isoDay(_range.start), to = isoDay(_range.end);
    return DataPage<Json>(
      key: ValueKey('$from$to'),
      title: 'กราฟยอดขาย',
      load: () async => asJson(await apiOf(context).get('/api/dashboard/sales', query: {'storeId': widget.shopId, 'from': from, 'to': to})),
      actions: (context, list) => [IconButton(tooltip: 'เลือกช่วงวันที่', icon: const Icon(Icons.date_range), onPressed: _pick)],
      children: (context, data, list) {
        final slots = asJsonList(data['slots']);
        final max = slots.fold<int>(1, (m, s) => asInt(s['revenue']) > m ? asInt(s['revenue']) : m);
        final types = asJson(data['byType']);
        final theme = Theme.of(context);
        final unit = asString(data['unit']);
        String label(String raw) => unit == 'hour' ? '$raw:00' : (unit == 'day' ? '${raw.substring(8)}/${raw.substring(5, 7)}' : '${raw.substring(5)}/${raw.substring(0, 4)}');
        return [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              children: [
                for (final (days, name) in const [(1, 'วันนี้'), (7, '7 วัน'), (30, '30 วัน'), (90, '90 วัน')])
                  ChoiceChip(label: Text(name), selected: _range == _last(days), onSelected: (_) => setState(() => _range = _last(days))),
              ],
            ),
          ),
          Metric('ยอดขาย ${thaiDate(from)} – ${thaiDate(to)}', baht(asInt(data['revenue']))),
          Metric('จำนวนออเดอร์', '${asInt(data['count'])}'),
          Metric('ช่วงก่อนหน้า (${asInt(data['previousCount'])} ออเดอร์)', baht(asInt(data['previousRevenue']))),
          SectionTitle(
            unit == 'hour'
                ? 'รายชั่วโมง'
                : unit == 'day'
                ? 'รายวัน'
                : 'รายเดือน',
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  for (final s in slots.where((s) => unit != 'hour' || asInt(s['count']) > 0))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          SizedBox(width: 52, child: Text(label(asString(s['label'])), style: theme.textTheme.labelSmall)),
                          Expanded(
                            child: LinearProgressIndicator(value: asInt(s['revenue']) / max, minHeight: 10, borderRadius: BorderRadius.circular(5)),
                          ),
                          SizedBox(
                            width: 72,
                            child: Text(baht(asInt(s['revenue'])), textAlign: TextAlign.right, style: theme.textTheme.labelSmall),
                          ),
                        ],
                      ),
                    ),
                  if (asInt(data['count']) == 0) const Text('ไม่มียอดขายในช่วงนี้'),
                ],
              ),
            ),
          ),
          for (final (key, name) in const [('dine_in', 'ทานที่ร้าน'), ('pickup', 'รับหน้าร้าน'), ('delivery', 'จัดส่ง')])
            if (types[key] != null) Row2(title: name, subtitle: '${asInt(asJson(types[key])['count'])} ออเดอร์', trailing: Text(baht(asInt(asJson(types[key])['revenue'])))),
          if (asJsonList(data['top']).isNotEmpty) const SectionTitle('เมนูขายดี'),
          for (final t in asJsonList(data['top'])) Row2(title: asString(t['name']), trailing: Text('${asInt(t['qty'])} จาน')),
        ];
      },
    );
  }
}
