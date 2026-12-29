import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import '../data/models.dart';
import '../admin/kit.dart' show getList, openPage;
import '../data/store_repository.dart';
import '../admin/counter_order.dart';
import '../pos/pay_page.dart';
import '../pos/pos_page.dart';
import 'orders_page.dart';

class BillsPage extends StatefulWidget {
  const BillsPage({super.key, required this.shopId});
  final int shopId;

  @override
  State<BillsPage> createState() => _BillsPageState();
}

class _BillsPageState extends State<BillsPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) {
        final repo = context.read<StoreRepository>();
        return PollBloc<List<Bill>>(() => repo.bills(widget.shopId), interval: const Duration(seconds: 15));
      },
      child: Scaffold(
        appBar: SearchAppBar(
          title: const Text('ขายและบิล'),
          onSearch: (q) => setState(() => _query = q),
          actions: [
            IconButton(
              tooltip: 'ใบเสร็จ',
              icon: const Icon(Icons.receipt_long),
              onPressed: () => openPage<void>(context, ReceiptsPage(shopId: widget.shopId)),
            ),
            IconButton(
              tooltip: 'กะเงินสด',
              icon: const Icon(Icons.savings),
              onPressed: () => openPage<void>(context, ShiftPage(shopId: widget.shopId)),
            ),
          ],
        ),
        floatingActionButton: Builder(
          builder: (context) => FloatingActionButton.extended(
            icon: const Icon(Icons.add_shopping_cart),
            label: const Text('ขายใหม่'),
            onPressed: () async {
              final list = context.read<PollBloc<List<Bill>>>();
              await openPage<void>(context, CounterOrderPage(shopId: widget.shopId));
              if (!list.isClosed) list.add(PollRequested());
            },
          ),
        ),
        body: PollView<List<Bill>>(
          builder: (context, all, _) {
            // Tables asking for the bill come first.
            final bills = all.where((b) => matchesSearch(_query, ['โต๊ะ ${b.table}'])).toList()..sort((a, b) => (b.wantsBill ? 1 : 0).compareTo(a.wantsBill ? 1 : 0));
            if (bills.isEmpty) return const MessageView(icon: Icons.table_restaurant, message: 'ไม่มีบิลค้าง · กด "ขายใหม่" เพื่อเริ่มขาย');
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                for (final b in bills)
                  Card(
                    color: b.wantsBill ? Theme.of(context).colorScheme.tertiaryContainer : null,
                    child: ListTile(
                      title: Text('โต๊ะ ${b.table ?? '-'}${b.wantsBill ? ' · เรียกเก็บเงิน' : ''}'),
                      subtitle: Text('${b.orderCount} ออเดอร์ · เปิด ${clock(b.openedAt)}${b.stale ? ' · ค้างนาน' : ''}'),
                      trailing: Text(baht(b.total), style: Theme.of(context).textTheme.titleLarge),
                      onTap: () async {
                        final list = context.read<PollBloc<List<Bill>>>();
                        await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => BillPage(billId: b.id)));
                        if (!list.isClosed) list.add(PollRequested());
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class BillPage extends StatelessWidget {
  const BillPage({super.key, required this.billId});
  final int billId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) {
        final repo = context.read<StoreRepository>();
        return PollBloc<BillDetail>(() => repo.bill(billId), interval: const Duration(seconds: 15));
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('บิล')),
        body: PollView<BillDetail>(
          builder: (context, detail, busy) => _BillBody(detail: detail, busy: busy.isNotEmpty),
        ),
      ),
    );
  }
}

class _BillBody extends StatelessWidget {
  const _BillBody({required this.detail, required this.busy});
  final BillDetail detail;
  final bool busy;

  Future<void> _pay(BuildContext context) async {
    final bloc = context.read<PollBloc<BillDetail>>();
    await openPage<bool>(context, PayPage(shopId: detail.bill.shopId, billId: detail.bill.id, total: detail.bill.total));
    if (!bloc.isClosed) bloc.add(PollRequested());
  }

  Future<void> _move(BuildContext context) async {
    final repo = context.read<StoreRepository>();
    final bloc = context.read<PollBloc<BillDetail>>();
    final shopId = detail.bill.shopId;
    try {
      final tables = await getList(repo.api, '/api/tables', query: {'storeId': shopId});
      if (!context.mounted) return;
      final name = await showModalBottomSheet<String>(
        context: context,
        builder: (c) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(title: Text('ย้ายไปโต๊ะ (ถ้าโต๊ะนั้นมีบิลอยู่ จะรวมบิล)')),
              for (final t in tables)
                if (asString(t['name']) != detail.bill.table)
                  ListTile(leading: const Icon(Icons.table_restaurant), title: Text('โต๊ะ ${t['name']}'), onTap: () => Navigator.pop(c, asString(t['name']))),
            ],
          ),
        ),
      );
      if (name == null || !context.mounted) return;
      final moved = asJson(await repo.api.post('/api/pos/bills/${detail.bill.id}/move', {'storeId': shopId, 'tableNumber': name}));
      if (!context.mounted) return;
      showMessage(context, asBool(moved['merged']) ? 'รวมเข้าบิลโต๊ะ $name แล้ว' : 'ย้ายไปโต๊ะ $name แล้ว');
      // A merged bill no longer exists under this number.
      asBool(moved['merged']) ? Navigator.pop(context) : bloc.add(PollRequested());
    } on ApiException catch (e) {
      if (context.mounted) showMessage(context, e.message);
    }
  }

  Future<void> _split(BuildContext context) async {
    final repo = context.read<StoreRepository>();
    final bloc = context.read<PollBloc<BillDetail>>();
    final picked = <int>{};
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: StatefulBuilder(
          builder: (c, set) => ListView(
            shrinkWrap: true,
            children: [
              const ListTile(title: Text('เลือกรายการที่จะแยกไปเป็นบิลใหม่')),
              for (final l in detail.lines)
                CheckboxListTile(
                  title: Text('${l.qty} × ${l.name}'),
                  secondary: Text(baht(l.price)),
                  value: picked.contains(l.id),
                  onChanged: (on) => set(() => on == true ? picked.add(l.id) : picked.remove(l.id)),
                ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton(onPressed: picked.isEmpty || picked.length >= detail.lines.length ? null : () => Navigator.pop(c, true), child: const Text('แยกบิล')),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok != true) return;
    bloc.add(
      PollActionRequested(
        'split',
        () => repo.api.post('/api/pos/bills/${detail.bill.id}/split', {'storeId': detail.bill.shopId, 'itemIds': picked.toList()}),
        success: 'แยกบิลแล้ว บิลใหม่อยู่ในรายการโต๊ะ',
      ),
    );
  }

  Future<void> _void(BuildContext context, OrderLine line) async {
    final repo = context.read<StoreRepository>();
    final bloc = context.read<PollBloc<BillDetail>>();
    final reason = await askText(context, title: 'ยกเลิก ${line.name}', hint: 'เหตุผล (บังคับ)', ok: 'ยกเลิกรายการ');
    if (reason == null) return;
    bloc.add(PollActionRequested('void', () => repo.api.post('/api/pos/items/${line.id}/void', {'storeId': detail.bill.shopId, 'reason': reason}), success: 'ยกเลิกรายการแล้ว'));
  }

  Future<void> _clear(BuildContext context) async {
    final repo = context.read<StoreRepository>();
    final bloc = context.read<PollBloc<BillDetail>>();
    final reason = await askText(context, title: 'เคลียร์โต๊ะโดยไม่รับเงิน', hint: 'เหตุผล (บังคับ)', ok: 'เคลียร์โต๊ะ');
    if (reason == null) return;
    bloc.add(PollActionRequested('clear', () => repo.clearBill(detail.bill.id, reason), success: 'เคลียร์โต๊ะแล้ว'));
  }

  @override
  Widget build(BuildContext context) {
    final bill = detail.bill;
    final theme = Theme.of(context);
    final canVoid = switch (context.read<AuthBloc<AdminUser>>().state) {
      SignedIn<AdminUser>(:final user) => user.canEditStore,
      _ => false,
    };
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(12),
      children: [
        Text('โต๊ะ ${bill.table ?? '-'}', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 8),
        for (final l in detail.lines)
          bill.isOpen && canVoid
              ? Row(
                  children: [
                    Expanded(child: LineTile(line: l, showPrice: true)),
                    IconButton(tooltip: 'ยกเลิก ${l.name}', icon: const Icon(Icons.delete_outline), onPressed: busy ? null : () => _void(context, l)),
                  ],
                )
              : LineTile(line: l, showPrice: true),
        const Divider(),
        Row(
          children: [
            Expanded(child: Text('รวม', style: theme.textTheme.titleLarge)),
            Text(baht(bill.total), style: theme.textTheme.headlineMedium),
          ],
        ),
        const SizedBox(height: 20),
        if (bill.isOpen) ...[
          FilledButton.icon(onPressed: busy || bill.total <= 0 ? null : () => _pay(context), icon: const Icon(Icons.payments), label: Text('รับเงิน ${baht(bill.total)}')),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(onPressed: busy || detail.lines.length < 2 ? null : () => _split(context), icon: const Icon(Icons.call_split), label: const Text('แยกบิล')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(onPressed: busy ? null : () => _move(context), icon: const Icon(Icons.swap_horiz), label: const Text('ย้าย/รวมโต๊ะ')),
              ),
            ],
          ),
          TextButton(
            onPressed: busy ? null : () => _clear(context),
            style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
            child: const Text('เคลียร์โต๊ะ (ไม่รับเงิน)'),
          ),
        ] else
          Center(child: Text(bill.status == 'paid' ? '✅ ชำระแล้ว' : 'ยกเลิกแล้ว', style: theme.textTheme.titleLarge)),
      ],
    );
  }
}
