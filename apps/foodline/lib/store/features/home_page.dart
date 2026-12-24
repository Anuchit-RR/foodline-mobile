import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import '../admin/counter_order.dart';
import '../admin/finance.dart';
import '../admin/marketing.dart';
import '../admin/staff.dart';
import '../admin/stock.dart';
import '../admin/tables.dart';
import '../blocs/shop_bloc.dart';
import '../data/models.dart';
import 'common.dart';
import '../data/store_repository.dart';

/// Today at a glance.
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.shop, required this.user, required this.goOrders, required this.goBills, required this.goMenu});
  final Shop shop;
  final AdminUser user;
  final VoidCallback goOrders;
  final VoidCallback goBills;
  final VoidCallback goMenu;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int? _openBills;
  int? _waitingBills;
  int? _soldOut;
  bool _switching = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = context.read<StoreRepository>();
    if (widget.user.can('sessions')) {
      try {
        final bills = await repo.bills(widget.shop.id);
        if (!mounted) return;
        setState(() {
          _openBills = bills.where((b) => b.isOpen).length;
          _waitingBills = bills.where((b) => b.wantsBill).length;
        });
      } on ApiException {
        // the tile shows a dash
      }
    }
    if (widget.user.can('menus')) {
      try {
        final menus = await repo.menus(widget.shop.id);
        if (mounted) setState(() => _soldOut = menus.where((m) => !m.available).length);
      } on ApiException {
        // the tile shows a dash
      }
    }
  }

  Future<void> _setOpen(bool open) async {
    if (!open && !await confirm(context, title: 'ปิดร้าน?', body: 'ลูกค้าจะสั่งไม่ได้จนกว่าจะเปิดอีกครั้ง', ok: 'ปิดร้าน')) return;
    if (!mounted) return;
    final repo = context.read<StoreRepository>();
    final shops = context.read<ShopBloc>();
    setState(() => _switching = true);
    try {
      await repo.updateShop(widget.shop.id, {'isOpen': open});
      shops.add(ShopsRequested());
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  List<({IconData icon, String label, VoidCallback onTap})> _shortcuts(BuildContext context) {
    final user = widget.user;
    final id = widget.shop.id;
    void open(Widget page) => openPage<void>(context, page);
    return [
      if (user.can('orders')) (icon: Icons.point_of_sale, label: 'สร้างออเดอร์', onTap: () => open(CounterOrderPage(shopId: id))),
      if (user.can('tables')) (icon: Icons.qr_code_2, label: 'โต๊ะและ QR', onTap: () => open(TablesPage(shopId: id))),
      if (user.canEditStore && user.can('promotions')) (icon: Icons.local_offer, label: 'โปรโมชั่น', onTap: () => open(PromotionsPage(shopId: id))),
      if (user.can('inventory')) (icon: Icons.inventory_2, label: 'สต๊อก', onTap: () => open(StockPage(shopId: id))),
      if (user.can('attendance')) (icon: Icons.schedule, label: 'ลงเวลา', onTap: () => open(TimeRecordsPage(shopId: id))),
      if (user.can('finance')) (icon: Icons.account_balance_wallet, label: 'การเงิน', onTap: () => open(FinancePage(shopId: id))),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final shop = widget.shop;
    final user = widget.user;
    final brand = Brand.of(context);
    final orders = user.can('orders') ? context.watch<PollBloc<OrdersView>>().state.data : null;
    final summary = orders?.summary;
    int count(List<String> statuses) => orders?.orders.where((o) => statuses.contains(o.status)).length ?? 0;
    String shown(int? n) => n == null ? '–' : '$n';

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            if (user.can('orders')) context.read<PollBloc<OrdersView>>().add(PollRequested());
            await _load();
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(top: 8, bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('สวัสดี ${user.name}', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    Text(shop.name, style: Theme.of(context).textTheme.headlineSmall),
                  ],
                ),
              ),
              HeroCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(summary?.sales == null ? 'ออเดอร์วันนี้' : 'ยอดขายวันนี้'),
                    const SizedBox(height: 4),
                    Text(
                      summary == null ? '–' : (summary.sales == null ? '${summary.orders}' : baht(summary.sales!)),
                      style: TextStyle(color: brand.onHero, fontSize: 38, fontWeight: FontWeight.w800, letterSpacing: -1),
                    ),
                    if (summary?.sales != null) Text('จาก ${summary!.orders} ออเดอร์', style: TextStyle(color: brand.gold)),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Icon(Icons.circle, size: 10, color: shop.isOpen ? const Color(0xFF6EE7A8) : const Color(0xFFFCA5A5)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(shop.isOpen ? 'เปิดร้าน · ลูกค้าสั่งได้' : 'ปิดร้าน · ไม่รับออเดอร์', style: const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                        if (user.canEditStore) Switch(value: shop.isOpen, activeThumbColor: brand.gold, activeTrackColor: const Color(0x66FFFFFF), onChanged: _switching ? null : _setOpen),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final width = (box.maxWidth - 12) / 2;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        for (final tile in [
                          if (user.can('orders')) ...[
                            StatTile(label: 'ออเดอร์ใหม่', value: shown(orders == null ? null : count(['pending'])), icon: Icons.notifications_active, color: brand.warning, onTap: widget.goOrders),
                            StatTile(label: 'กำลังทำ / พร้อมส่ง', value: shown(orders == null ? null : count(['accepted', 'preparing', 'ready'])), icon: Icons.soup_kitchen, onTap: widget.goOrders),
                          ],
                          if (user.can('sessions'))
                            StatTile(
                              label: (_waitingBills ?? 0) > 0 ? 'บิลเปิดอยู่ · รอคิดเงิน $_waitingBills' : 'บิลเปิดอยู่',
                              value: shown(_openBills),
                              icon: Icons.table_restaurant,
                              color: (_waitingBills ?? 0) > 0 ? brand.warning : null,
                              onTap: widget.goBills,
                            ),
                          if (user.can('menus')) StatTile(label: 'เมนูที่หมด', value: shown(_soldOut), icon: Icons.no_meals, color: brand.gold, onTap: widget.goMenu),
                        ])
                          SizedBox(width: width, child: tile),
                      ],
                    );
                  },
                ),
              ),
              if (_shortcuts(context).isNotEmpty) ...[
                const SectionTitle('ทางลัด'),
                IconGrid(_shortcuts(context)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
