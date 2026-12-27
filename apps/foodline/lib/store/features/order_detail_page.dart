import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import '../../chat_page.dart';
import '../data/models.dart';
import '../data/store_repository.dart';
import 'orders_page.dart';

class OrderDetailPage extends StatelessWidget {
  const OrderDetailPage({super.key, required this.orders, required this.orderId});

  /// The live order feed of the shop, so this page updates as things happen.
  final PollBloc<OrdersView> orders;
  final int orderId;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PollBloc<OrdersView>, PollState<OrdersView>>(
      bloc: orders,
      listenWhen: (a, b) => a.noticeId != b.noticeId && (ModalRoute.of(context)?.isCurrent ?? false),
      listener: (context, s) => showMessage(context, s.notice ?? ''),
      builder: (context, state) {
        final order = state.data?.orders.where((o) => o.id == orderId).firstOrNull;
        return Scaffold(
          appBar: AppBar(
            title: Text('ออเดอร์ #$orderId'),
            actions: [if (order != null) IconButton(tooltip: 'พิมพ์ใบครัว', icon: const Icon(Icons.print), onPressed: () => printOrderTicket(context, order))],
          ),
          body: order == null ? const Center(child: Text('ไม่พบออเดอร์นี้แล้ว')) : _Body(order: order, orders: orders, busy: state.busy.contains('order-$orderId')),
        );
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.order, required this.orders, required this.busy});
  final ShopOrder order;
  final PollBloc<OrdersView> orders;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final repo = context.read<StoreRepository>();
    final next = order.next;
    final job = order.job;
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        ListTile(
          title: Text(order.typeLabel, style: theme.textTheme.titleLarge),
          subtitle: Text(dayAndClock(order.createdAt)),
        ),
        if (order.customer != null || order.phone != null)
          ListTile(
            leading: const Icon(Icons.person),
            title: Text(order.customer ?? 'ลูกค้า'),
            subtitle: order.phone == null ? null : Text(order.phone!),
            trailing: order.phone == null ? null : IconButton.filledTonal(icon: const Icon(Icons.call), onPressed: () => callPhone(order.phone!)),
          ),
        if (order.address != null)
          ListTile(
            leading: const Icon(Icons.place),
            title: Text(order.address!),
            trailing: IconButton.filledTonal(
              icon: const Icon(Icons.navigation),
              onPressed: () => navigateTo(lat: order.lat, lng: order.lng, address: order.address),
            ),
          ),
        if (order.type != 'dine_in')
          ListTile(
            leading: const Icon(Icons.chat),
            title: const Text('แชทกับลูกค้าและไรเดอร์'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ChatPage(title: 'ออเดอร์ #${order.id}', me: 'shop', api: repo.api, path: '/api/orders/${order.id}/messages'),
              ),
            ),
          ),
        if (job != null && job.isOpen && job.lat != null && job.lng != null)
          ListTile(
            leading: const Icon(Icons.two_wheeler),
            title: const Text('ดูตำแหน่งไรเดอร์บนแผนที่'),
            subtitle: Text('อัปเดตล่าสุด ${clockOf(job.seenAt)}'),
            onTap: () => navigateTo(lat: job.lat, lng: job.lng),
          ),
        if (job?.proofUrl case final url?)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('📷 รูปยืนยันการส่ง'),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(url, height: 220, fit: BoxFit.cover),
                ),
              ],
            ),
          ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final l in order.lines) LineTile(line: l, showPrice: true),
                const Divider(),
                if (order.deliveryFee > 0) _Sum('ค่าส่ง', baht(order.deliveryFee)),
                if (order.discount > 0) _Sum('ส่วนลด', '-${baht(order.discount)}'),
                _Sum('รวม', baht(order.total), strong: true),
                if (order.remark != null) Text('หมายเหตุ: ${order.remark}', style: TextStyle(color: theme.colorScheme.error)),
              ],
            ),
          ),
        ),
        if (job != null)
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.delivery_dining),
                  title: Text(job.label),
                  subtitle: job.riderName == null ? null : Text(job.riderName!),
                  trailing: job.riderPhone == null ? null : IconButton.filledTonal(icon: const Icon(Icons.call), onPressed: () => callPhone(job.riderPhone!)),
                ),
                if (!order.isDone && (job.isOpen || job.status == 'cancelled'))
                  OverflowBar(
                    children: [
                      if (job.isSearching || job.needsAttention)
                        TextButton(
                          onPressed: busy ? null : () => orders.add(PollActionRequested('order-${order.id}', () => repo.jobAction(job.id, 'rebroadcast'), success: 'เรียกไรเดอร์อีกครั้งแล้ว')),
                          child: const Text('เรียกไรเดอร์ใหม่'),
                        ),
                      if (job.isOpen)
                        TextButton(
                          onPressed: busy
                              ? null
                              : () async {
                                  if (!await confirm(context, title: 'ยกเลิกงานไรเดอร์?', body: 'ร้านจะต้องจัดส่งเอง')) return;
                                  orders.add(PollActionRequested('order-${order.id}', () => repo.jobAction(job.id, 'cancel'), success: 'ยกเลิกงานไรเดอร์แล้ว'));
                                },
                          child: const Text('ส่งเอง'),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        if (order.slipUrl != null)
          Card(
            child: Column(
              children: [
                const ListTile(title: Text('สลิปการโอน'), subtitle: Text('แตะรูปเพื่อเปิดขนาดเต็ม')),
                InkWell(
                  onTap: () => openUrl(order.slipUrl!),
                  child: Image.network(
                    order.slipUrl!,
                    height: 320,
                    errorBuilder: (_, _, _) => const Padding(padding: EdgeInsets.all(24), child: Text('โหลดรูปไม่ได้')),
                  ),
                ),
              ],
            ),
          ),
        if (!order.isDone)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (next != null)
                  NextStepButton(quiet: order.status == 'ready' && order.riderPending, onPressed: busy ? null : () => changeOrderStatus(context, orders, order, next.$1), child: Text(next.$2)),
                TextButton(
                  onPressed: busy ? null : () => changeOrderStatus(context, orders, order, 'rejected'),
                  style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
                  child: const Text('ยกเลิกออเดอร์'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Sum extends StatelessWidget {
  const _Sum(this.label, this.value, {this.strong = false});
  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final style = strong ? Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold) : null;
    return Row(
      children: [
        Expanded(child: Text(label, style: style)),
        Text(value, style: style),
      ],
    );
  }
}
