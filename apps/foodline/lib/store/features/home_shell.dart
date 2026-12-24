import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../blocs/alarm_bloc.dart';
import '../blocs/shop_bloc.dart';
import '../data/models.dart';
import '../data/store_repository.dart';
import 'bills_page.dart';
import 'home_page.dart';
import 'manage_page.dart';
import 'menu_page.dart';
import 'orders_page.dart';

enum ShopTab {
  home(null, 'หน้าหลัก', Icons.dashboard),
  orders('orders', 'ออเดอร์', Icons.receipt_long),
  bills('sessions', 'โต๊ะ/บิล', Icons.table_restaurant),
  menu('menus', 'เมนู', Icons.restaurant_menu),
  settings(null, 'จัดการ', Icons.tune);

  const ShopTab(this.permission, this.label, this.icon);
  final String? permission;
  final String label;
  final IconData icon;
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.user});
  final AdminUser user;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  late final _tabs = [for (final t in ShopTab.values) if (t.permission == null || widget.user.can(t.permission!)) t];
  late ShopTab _tab = _tabs.first;
  StreamSubscription<String>? _taps;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The shop's phone stays awake while the app is in front.
    WakelockPlus.enable().catchError((_) {});
    _taps = context.read<PushService>().taps.listen((url) {
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
      final target = url.contains('/sessions') ? ShopTab.bills : ShopTab.orders;
      if (_tabs.contains(target)) setState(() => _tab = target);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) context.read<AlarmBloc>().add(AlarmForeground(true));
    if (state == AppLifecycleState.paused) context.read<AlarmBloc>().add(AlarmForeground(false));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    WakelockPlus.disable().catchError((_) {});
    _taps?.cancel();
    super.dispose();
  }

  void _go(ShopTab tab) {
    if (_tabs.contains(tab)) setState(() => _tab = tab);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ShopBloc, ShopState>(
      builder: (context, shops) {
        final shop = shops.selected;
        if (shop == null) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('Foodline'),
              actions: [IconButton(icon: const Icon(Icons.logout), onPressed: () => context.read<AuthBloc<AdminUser>>().add(AuthLogoutRequested()))],
            ),
            body: shops.loading
                ? const Center(child: CircularProgressIndicator())
                : MessageView(
                    icon: Icons.storefront,
                    message: shops.error ?? 'บัญชีนี้ยังไม่ได้รับสิทธิ์ดูร้านใด',
                    onRetry: () => context.read<ShopBloc>().add(ShopsRequested()),
                  ),
          );
        }
        // Everything below belongs to one shop: a new key starts it over.
        return _ShopScope(
          key: ValueKey(shop.id),
          shop: shop,
          user: widget.user,
          child: Builder(
            builder: (context) => Scaffold(
              body: IndexedStack(
                index: _tabs.indexOf(_tab),
                children: [
                  for (final t in _tabs)
                    switch (t) {
                      ShopTab.home => _tab == t
                          ? HomePage(
                              shop: shop,
                              user: widget.user,
                              goOrders: () => _go(ShopTab.orders),
                              goBills: () => _go(ShopTab.bills),
                              goMenu: () => _go(ShopTab.menu),
                            )
                          : const SizedBox.shrink(),
                      ShopTab.orders => OrdersPage(shop: shop),
                      ShopTab.bills => _tab == t ? BillsPage(shop: shop) : const SizedBox.shrink(),
                      ShopTab.menu => _tab == t ? MenuPage(shop: shop, canEdit: widget.user.canEditStore) : const SizedBox.shrink(),
                      ShopTab.settings => _tab == t ? ManagePage(shop: shop, user: widget.user) : const SizedBox.shrink(),
                    },
                ],
              ),
              bottomNavigationBar: _tabs.length < 2
                  ? null
                  : NavigationBar(
                      selectedIndex: _tabs.indexOf(_tab),
                      onDestinationSelected: (i) => setState(() => _tab = _tabs[i]),
                      destinations: [for (final t in _tabs) NavigationDestination(icon: Icon(t.icon), label: t.label)],
                    ),
            ),
          ),
        );
      },
    );
  }
}

/// The order feed lives above the tabs so new orders ring whichever tab is open.
class _ShopScope extends StatelessWidget {
  const _ShopScope({super.key, required this.shop, required this.user, required this.child});
  final Shop shop;
  final AdminUser user;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!user.can('orders')) return child;
    return BlocProvider(
      lazy: false,
      create: (context) {
        final repo = context.read<StoreRepository>();
        final push = context.read<PushService>();
        final bloc = PollBloc<OrdersView>(() => repo.orders(shop.id), interval: const Duration(seconds: 10))..add(PollRequested());
        final sub = push.messages.listen((_) => bloc.add(PollRequested()));
        bloc.stream.listen(null, onDone: sub.cancel);
        return bloc;
      },
      child: BlocListener<PollBloc<OrdersView>, PollState<OrdersView>>(
        listener: (context, s) {
          if (s.data != null) context.read<AlarmBloc>().add(PendingOrdersChanged(s.data!.pendingIds));
        },
        child: child,
      ),
    );
  }
}
