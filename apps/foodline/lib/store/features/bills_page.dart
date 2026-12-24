import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';
import 'package:image_picker/image_picker.dart';

import '../data/models.dart';
import '../data/store_repository.dart';
import 'orders_page.dart';

class BillsPage extends StatefulWidget {
  const BillsPage({super.key, required this.shop});
  final Shop shop;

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
        return PollBloc<List<Bill>>(() => repo.bills(widget.shop.id), interval: const Duration(seconds: 15));
      },
      child: Scaffold(
        appBar: SearchAppBar(title: const Text('โต๊ะและบิล'), onSearch: (q) => setState(() => _query = q)),
        body: PollView<List<Bill>>(
          builder: (context, all, _) {
            // Tables asking for the bill come first.
            final bills = all.where((b) => matchesSearch(_query, ['โต๊ะ ${b.table}'])).toList()..sort((a, b) => (b.wantsBill ? 1 : 0).compareTo(a.wantsBill ? 1 : 0));
            if (bills.isEmpty) return const MessageView(icon: Icons.table_restaurant, message: 'ไม่มีโต๊ะที่เปิดบิลอยู่');
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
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

  Future<void> _cash(BuildContext context) async {
    final repo = context.read<StoreRepository>();
    final bloc = context.read<PollBloc<BillDetail>>();
    if (!await confirm(context, title: 'รับเงินสด ${baht(detail.bill.total)} แล้ว?', ok: 'ปิดบิล')) return;
    bloc.add(PollActionRequested('pay', () => repo.pay(detail.bill.id, 'cash'), success: 'ปิดบิลแล้ว'));
  }

  Future<void> _transfer(BuildContext context) async {
    final repo = context.read<StoreRepository>();
    final bloc = context.read<PollBloc<BillDetail>>();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Icons.photo_camera), title: const Text('ถ่ายรูปสลิป'), onTap: () => Navigator.pop(c, ImageSource.camera)),
            ListTile(leading: const Icon(Icons.photo_library), title: const Text('เลือกจากเครื่อง'), onTap: () => Navigator.pop(c, ImageSource.gallery)),
          ],
        ),
      ),
    );
    if (source == null) return;
    final photo = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 80);
    if (photo == null) return;
    bloc.add(PollActionRequested('pay', () async => repo.pay(detail.bill.id, 'transfer', slipUrl: await repo.uploadImage(photo.path)), success: 'ปิดบิลแล้ว'));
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
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(12),
      children: [
        Text('โต๊ะ ${bill.table ?? '-'}', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 8),
        for (final l in detail.lines) LineTile(line: l, showPrice: true),
        const Divider(),
        Row(
          children: [
            Expanded(child: Text('รวม', style: theme.textTheme.titleLarge)),
            Text(baht(bill.total), style: theme.textTheme.headlineMedium),
          ],
        ),
        const SizedBox(height: 20),
        if (bill.isOpen) ...[
          FilledButton.icon(onPressed: busy ? null : () => _cash(context), icon: const Icon(Icons.payments), label: const Text('รับเงินสด')),
          const SizedBox(height: 10),
          FilledButton.tonalIcon(onPressed: busy ? null : () => _transfer(context), icon: const Icon(Icons.qr_code), label: const Text('รับโอน / QR (แนบสลิป)')),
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
