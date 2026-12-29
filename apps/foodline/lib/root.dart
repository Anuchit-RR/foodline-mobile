import 'package:flutter/material.dart';
import 'package:foodline_core/foodline_core.dart';

import 'rider/rider_app.dart';
import 'role.dart';
import 'store/store_app.dart';

class FoodlineRoot extends StatefulWidget {
  const FoodlineRoot({super.key, required this.storeApi, required this.riderApi, required this.push, required this.roleStore, required this.prefs});

  final ApiClient storeApi;
  final ApiClient riderApi;
  final PushService push;
  final TokenStore roleStore;
  final TokenStore prefs;

  @override
  State<FoodlineRoot> createState() => _FoodlineRootState();
}

class _FoodlineRootState extends State<FoodlineRoot> {
  String? _role;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    var role = await widget.roleStore.read();
    // Someone already signed in before the two apps were merged keeps going straight in.
    if (role == null && await widget.storeApi.tokens.read() != null) role = 'store';
    if (role == null && await widget.riderApi.tokens.read() != null) role = 'rider';
    if (!mounted) return;
    _apply(role);
  }

  void _apply(String? role) {
    if (role != null) widget.push.use(role == 'rider' ? widget.riderApi : widget.storeApi, role);
    setState(() {
      _role = role;
      _loading = false;
    });
  }

  Future<void> _choose(String role) async {
    await widget.roleStore.write(role);
    if (mounted) _apply(role);
  }

  Future<void> _change() async {
    await widget.roleStore.clear();
    if (mounted) setState(() => _role = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _role == null) {
      return LookBuilder(
        builder: (look) => MaterialApp(
          title: 'Foodline',
          theme: foodlineTheme(Brightness.light, look),
          darkTheme: foodlineTheme(Brightness.dark, look),
          themeMode: look.mode,
          builder: lookTextSize(look),
          home: _loading ? const Scaffold(body: Center(child: CircularProgressIndicator())) : RolePage(onChosen: _choose),
        ),
      );
    }
    return RoleScope(
      change: _change,
      child: _role == 'rider'
          ? RiderApp(key: const ValueKey('rider'), api: widget.riderApi, push: widget.push)
          : StoreApp(key: const ValueKey('store'), api: widget.storeApi, push: widget.push, prefs: widget.prefs),
    );
  }
}

class RolePage extends StatelessWidget {
  const RolePage({super.key, required this.onChosen});
  final void Function(String role) onChosen;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                children: [
                  const BrandMark(subtitle: 'เลือกวิธีใช้งานของคุณ'),
                  const SizedBox(height: 32),
                  _Choice(icon: Icons.storefront, title: 'ร้านค้า', detail: 'รับออเดอร์ คิดเงิน จัดการเมนูและร้าน', onTap: () => onChosen('store')),
                  _Choice(icon: Icons.delivery_dining, title: 'ไรเดอร์', detail: 'รับงานจัดส่ง นำทาง ดูรายได้', onTap: () => onChosen('rider')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.icon, required this.title, required this.detail, required this.onTap});
  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      contentPadding: const EdgeInsets.all(20),
      leading: IconBadge(icon, size: 52),
      title: Text(title, style: Theme.of(context).textTheme.titleLarge),
      subtitle: Text(detail),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );
}
