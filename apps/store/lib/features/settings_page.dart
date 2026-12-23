import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import '../blocs/alarm_bloc.dart';
import '../blocs/shop_bloc.dart';
import '../data/models.dart';
import '../data/store_repository.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.shop, required this.user});
  final Shop shop;
  final AdminUser user;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool? _lineAlerts;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    context.read<StoreRepository>().lineStaffAlerts(widget.shop.id).then((v) {
      if (mounted) setState(() => _lineAlerts = v);
    }).catchError((_) {});
  }

  Future<void> _save(Future<void> Function() change) async {
    final shops = context.read<ShopBloc>();
    setState(() => _busy = true);
    try {
      await change();
      shops.add(ShopsRequested());
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shop = widget.shop;
    final repo = context.read<StoreRepository>();
    final canEdit = widget.user.canEditStore && !_busy;
    final push = context.read<PushService>();
    final shops = context.watch<ShopBloc>().state.shops;
    return Scaffold(
      appBar: AppBar(title: const Text('ร้านของฉัน')),
      body: ListView(
        children: [
          if (shops.length > 1)
            ListTile(
              leading: const Icon(Icons.swap_horiz),
              title: const Text('สลับร้าน'),
              trailing: DropdownButton<int>(
                value: shop.id,
                items: [for (final s in shops) DropdownMenuItem(value: s.id, child: Text(s.name))],
                onChanged: (id) {
                  if (id != null) context.read<ShopBloc>().add(ShopSelected(id));
                },
              ),
            ),
          SwitchListTile(
            title: const Text('เปิดร้าน'),
            subtitle: Text(shop.isOpen ? 'ลูกค้าสั่งได้' : 'ปิดรับออเดอร์'),
            value: shop.isOpen,
            onChanged: canEdit
                ? (on) async {
                    if (!on && !await confirm(context, title: 'ปิดร้าน?', body: 'ลูกค้าจะสั่งไม่ได้จนกว่าจะเปิดอีกครั้ง', ok: 'ปิดร้าน')) return;
                    await _save(() => repo.updateShop(shop.id, {'isOpen': on}));
                  }
                : null,
          ),
          SwitchListTile(
            title: const Text('รับออเดอร์จัดส่ง'),
            value: shop.deliveryEnabled,
            onChanged: canEdit ? (on) => _save(() => repo.updateShop(shop.id, {'deliveryEnabled': on})) : null,
          ),
          const Divider(),
          BlocBuilder<AlarmBloc, AlarmState>(
            builder: (context, alarm) => SwitchListTile(
              title: const Text('เสียงเตือนออเดอร์ใหม่ในแอป'),
              value: alarm.soundOn,
              onChanged: (on) => context.read<AlarmBloc>().add(AlarmSoundToggled(on)),
            ),
          ),
          if (_lineAlerts != null)
            SwitchListTile(
              title: const Text('ส่งแจ้งเตือนร้านเข้า LINE ด้วย'),
              subtitle: const Text('ปิดเมื่อใช้แอปแล้ว · ข้อความลูกค้าและการลงเวลายังส่งตามเดิม'),
              value: _lineAlerts!,
              onChanged: canEdit
                  ? (on) async {
                      if (!on && !push.isAvailable) {
                        showMessage(context, 'แอปนี้ยังรับแจ้งเตือนไม่ได้ จึงยังปิด LINE ไม่ได้');
                        return;
                      }
                      await _save(() async {
                        await repo.setLineStaffAlerts(shop.id, on);
                        if (mounted) setState(() => _lineAlerts = on);
                      });
                    }
                  : null,
            ),
          if (!push.isAvailable)
            const ListTile(
              leading: Icon(Icons.notifications_off),
              title: Text('ยังไม่ได้ตั้งค่าแจ้งเตือน'),
              subtitle: Text('เสียงจะดังเฉพาะตอนเปิดแอปค้างไว้'),
            ),
          if (push.isAvailable) PushTestTile(push: push),
          const Divider(),
          ListTile(leading: const Icon(Icons.person), title: Text(widget.user.name), subtitle: Text(widget.user.email)),
          ListTile(leading: const Icon(Icons.language), title: const Text('การเงิน รายงาน โปรโมชั่น'), subtitle: const Text('จัดการบนเว็บ'), onTap: () => openUrl('${AppConfig.apiBaseUrl}/admin')),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('ออกจากระบบ'),
            onTap: () async {
              final auth = context.read<AuthBloc<AdminUser>>();
              if (await confirm(context, title: 'ออกจากระบบ?', body: 'เครื่องนี้จะไม่ได้รับแจ้งเตือนอีก')) auth.add(AuthLogoutRequested());
            },
          ),
        ],
      ),
    );
  }
}
