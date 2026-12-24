/// Every order of the shop, newest first, a page at a time. Read-only: live orders are worked from the order list.
library;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import '../admin/kit.dart';
import '../data/models.dart';
import '../data/store_repository.dart';
import 'orders_page.dart' show LineTile;

const _status = {'pending': 'ใหม่', 'accepted': 'รับแล้ว', 'preparing': 'กำลังทำ', 'ready': 'พร้อม', 'completed': 'สำเร็จ', 'rejected': 'ยกเลิก'};
const _page = 30;

class OrderHistoryPage extends StatelessWidget {
  const OrderHistoryPage({super.key, required this.shopId});
  final int shopId;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<StoreRepository>();
    return PagedPage<ShopOrder>(
      title: 'ประวัติออเดอร์',
      load: (before, _) async {
        final orders = await repo.orderHistory(shopId, before: before as int?, limit: _page);
        return (items: orders, next: orders.length < _page ? null : orders.last.id);
      },
      matches: (o, q) => matchesSearch(q, ['#${o.id}', o.customer, o.phone, o.table, o.address, for (final l in o.lines) l.name]),
      empty: const Empty('ยังไม่มีออเดอร์'),
      itemBuilder: (context, o, _) => Row2(
        title: '#${o.id} · ${o.typeLabel} · ${baht(o.total)}',
        subtitle: [dayAndClock(o.createdAt), ?o.customer].join(' · '),
        pill: _status[o.status] ?? o.status,
        onTap: () => showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          builder: (context) => ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Text('ออเดอร์ #${o.id} · ${baht(o.total)}', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              for (final l in o.lines) LineTile(line: l, showPrice: true),
              if (o.remark != null) Text('หมายเหตุ: ${o.remark}'),
              if (o.address != null) Text('ส่งที่: ${o.address}'),
              if (o.phone != null) Text('โทร: ${o.phone}'),
            ],
          ),
        ),
      ),
    );
  }
}
