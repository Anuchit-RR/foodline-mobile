import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import '../blocs/alarm_bloc.dart';
import '../data/models.dart';
import '../data/store_repository.dart';
import 'common.dart' show openPage;
import 'order_detail_page.dart';
import 'order_history_page.dart';

enum OrderFilter {
  incoming('ใหม่', ['pending']),
  cooking('กำลังทำ', ['accepted', 'preparing']),
  ready('พร้อม/ส่ง', ['ready']),
  done('จบแล้ว', ['completed', 'rejected']);

  const OrderFilter(this.label, this.statuses);
  final String label;
  final List<String> statuses;
}

/// Shared by the list and the detail page: ask where a mistake would hurt, then send.
Future<void> changeOrderStatus(BuildContext context, PollBloc<OrdersView> bloc, ShopOrder order, String status) async {
  final repo = context.read<StoreRepository>();
  if (status == 'rejected') {
    final ok = await confirm(
      context,
      title: order.status == 'pending' ? 'ปฏิเสธออเดอร์ #${order.id}?' : 'ยกเลิกออเดอร์ #${order.id}?',
      body: order.riderHasIt ? 'ไรเดอร์รับงานนี้แล้ว จะถูกยกเลิกงานด้วย' : 'ลูกค้าจะได้รับแจ้งทาง LINE',
      ok: 'ยกเลิกออเดอร์',
      danger: true,
    );
    if (!ok) return;
  }
  if (status == 'completed' && order.riderPending) {
    if (!context.mounted) return;
    final ok = await confirm(
      context,
      title: order.riderHasIt ? 'ไรเดอร์กำลังทำงานนี้อยู่' : 'กำลังหาไรเดอร์อยู่',
      body: 'ปกติออเดอร์จะปิดเองเมื่อไรเดอร์ส่งสำเร็จ ต้องการปิดเลยหรือไม่',
      ok: 'ปิดออเดอร์',
    );
    if (!ok) return;
  }
  bloc.add(PollActionRequested('order-${order.id}', () => repo.setOrderStatus(order.id, status)));
}

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key, required this.shop});
  final Shop shop;

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  OrderFilter _filter = OrderFilter.incoming;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: SearchAppBar(
        onSearch: (q) => setState(() => _query = q),
        title: Text(widget.shop.isOpen ? widget.shop.name : '${widget.shop.name} (ปิดร้าน)'),
        actions: [
          BlocBuilder<AlarmBloc, AlarmState>(
            builder: (context, alarm) => alarm.ringing
                ? Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilledButton.icon(onPressed: () => context.read<AlarmBloc>().add(AlarmSilenced()), icon: const Icon(Icons.volume_off), label: const Text('ปิดเสียง')),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
      body: PollView<OrdersView>(
        builder: (context, view, busy) {
          // A search looks through every order, whichever tab it is in.
          final orders = view.orders
              .where(
                (o) => _query.isEmpty ? _filter.statuses.contains(o.status) : matchesSearch(_query, ['#${o.id}', o.customer, o.phone, o.table, o.address, o.remark, for (final l in o.lines) l.name]),
              )
              .toList();
          // Oldest first while there is work to do; newest first in the history.
          if (_filter != OrderFilter.done) orders.sort((a, b) => a.id.compareTo(b.id));
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              if (view.summary case final s?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text('วันนี้ ${s.orders} ออเดอร์${s.sales == null ? '' : ' · ${baht(s.sales!)}'}', style: Theme.of(context).textTheme.titleMedium),
                ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: SegmentedButton<OrderFilter>(
                  showSelectedIcon: false,
                  segments: [
                    for (final f in OrderFilter.values)
                      ButtonSegment(
                        value: f,
                        label: Text(
                          f == OrderFilter.done ? f.label : '${f.label} ${view.orders.where((o) => f.statuses.contains(o.status)).length}',
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.fade,
                        ),
                      ),
                  ],
                  selected: {_filter},
                  onSelectionChanged: (s) => setState(() => _filter = s.first),
                ),
              ),
              if (orders.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(48),
                  child: Center(child: Text('ไม่มีออเดอร์')),
                ),
              for (final o in orders) OrderCard(order: o, busy: busy.contains('order-${o.id}')),
              if (_filter == OrderFilter.done)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: OutlinedButton.icon(onPressed: () => openPage<void>(context, OrderHistoryPage(shopId: widget.shop.id)), icon: const Icon(Icons.history), label: const Text('ประวัติออเดอร์ทั้งหมด')),
                ),
            ],
          );
        },
      ),
    );
  }
}

class OrderCard extends StatelessWidget {
  const OrderCard({super.key, required this.order, required this.busy});
  final ShopOrder order;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bloc = context.read<PollBloc<OrdersView>>();
    final next = order.next;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => OrderDetailPage(orders: bloc, orderId: order.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text('#${order.id} · ${order.typeLabel}', style: theme.textTheme.titleMedium)),
                  Text(baht(order.total), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                ],
              ),
              Text(
                [
                  timeAgo(order.createdAt),
                  ?order.customer,
                  if (order.roundTime != null) 'รอบ ${order.roundTime}',
                  if (order.scheduledAt != null) 'นัด ${dayAndClock(order.scheduledAt)}',
                  if (order.status == 'rejected') 'ยกเลิกแล้ว',
                ].join(' · '),
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              for (final l in order.lines) LineTile(line: l),
              if (order.remark != null)
                Text(
                  'หมายเหตุ: ${order.remark}',
                  style: TextStyle(color: theme.colorScheme.error, fontWeight: FontWeight.w600),
                ),
              if (order.job case final job? when !order.isDone)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '🛵 ${job.label}${job.riderName == null ? '' : ' · ${job.riderName}'}',
                    style: TextStyle(color: job.needsAttention ? theme.colorScheme.error : theme.colorScheme.primary),
                  ),
                ),
              if (next != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (order.status == 'pending') ...[
                      OutlinedButton(onPressed: busy ? null : () => changeOrderStatus(context, bloc, order, 'rejected'), child: const Text('ปฏิเสธ')),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: NextStepButton(
                        quiet: order.status == 'ready' && order.riderPending,
                        onPressed: busy ? null : () => changeOrderStatus(context, bloc, order, next.$1),
                        child: busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Text(next.$2),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class NextStepButton extends StatelessWidget {
  const NextStepButton({super.key, required this.quiet, required this.onPressed, required this.child});
  final bool quiet;
  final VoidCallback? onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) => quiet ? OutlinedButton(onPressed: onPressed, child: child) : FilledButton(onPressed: onPressed, child: child);
}

class LineTile extends StatelessWidget {
  const LineTile({super.key, required this.line, this.showPrice = false});
  final OrderLine line;
  final bool showPrice;

  @override
  Widget build(BuildContext context) {
    final extra = [...line.options, ?line.remark].join(', ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 34,
            child: Text('${line.qty}×', style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(line.free ? '${line.name} (ฟรี)' : line.name),
                if (extra.isNotEmpty) Text(extra, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          if (showPrice) Text(line.free ? 'ฟรี' : baht(line.price)),
        ],
      ),
    );
  }
}
