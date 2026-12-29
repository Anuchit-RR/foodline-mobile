/// Everything that is set once and rarely touched, in one place.
library;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';
import 'package:geolocator/geolocator.dart';

import '../admin/tables.dart';
import '../blocs/alarm_bloc.dart';
import '../data/models.dart';
import '../data/store_repository.dart';
import '../pos/pos_page.dart';
import 'common.dart';
import 'store_settings.dart';

class ShopSettingsPage extends StatefulWidget {
  const ShopSettingsPage({super.key, required this.shopId, required this.user});
  final int shopId;
  final AdminUser user;

  static bool allows(AdminUser user) => (user.can('stores') && user.canEditStore) || user.can('tables') || user.can('sessions') || user.can('orders');

  @override
  State<ShopSettingsPage> createState() => _ShopSettingsPageState();
}

class _ShopSettingsPageState extends State<ShopSettingsPage> {
  bool? _lineAlerts;

  @override
  void initState() {
    super.initState();
    context
        .read<StoreRepository>()
        .lineStaffAlerts(widget.shopId)
        .then((v) {
          if (mounted) setState(() => _lineAlerts = v);
        })
        .catchError((_) {});
  }

  Future<void> _setLineAlerts(bool on) async {
    if (!on && !context.read<PushService>().isAvailable) return showMessage(context, 'แอปนี้ยังรับแจ้งเตือนไม่ได้ จึงยังปิด LINE ไม่ได้');
    try {
      await context.read<StoreRepository>().setLineStaffAlerts(widget.shopId, on);
      if (mounted) setState(() => _lineAlerts = on);
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final id = widget.shopId;
    final push = context.read<PushService>();
    Widget row(IconData icon, String title, Widget Function() page) =>
        ListTile(leading: IconBadge(icon), title: Text(title), trailing: const Icon(Icons.chevron_right), onTap: () => openPage<void>(context, page()));
    return Scaffold(
      appBar: AppBar(title: const Text('ตั้งค่าร้าน')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (user.can('stores') && user.canEditStore) StoreSettingsCard(shopId: id),
          if (user.can('tables') || user.can('sessions')) ...[
            const SectionTitle('หน้าร้าน'),
            GroupCard(
              children: [
                if (user.can('tables')) row(Icons.table_restaurant, 'โต๊ะและ QR', () => TablesPage(shopId: id)),
                if (user.can('sessions')) row(Icons.print, 'พร้อมเพย์ ใบเสร็จ เครื่องพิมพ์', () => PosSettingsPage(shopId: id)),
              ],
            ),
          ],
          const SectionTitle('การแจ้งเตือน'),
          PushPermissionCard(push: context.read<PushService>(), openSettings: Geolocator.openAppSettings),
          GroupCard(
            children: [
              BlocBuilder<AlarmBloc, AlarmState>(
                builder: (context, alarm) =>
                    SwitchListTile(title: const Text('เสียงเตือนออเดอร์ใหม่ในแอป'), value: alarm.soundOn, onChanged: (on) => context.read<AlarmBloc>().add(AlarmSoundToggled(on))),
              ),
              if (_lineAlerts != null)
                SwitchListTile(
                  title: const Text('ส่งแจ้งเตือนร้านเข้า LINE ด้วย'),
                  subtitle: const Text('ปิดเมื่อใช้แอปแล้ว · ข้อความลูกค้าและการลงเวลายังส่งตามเดิม'),
                  value: _lineAlerts!,
                  onChanged: user.canEditStore ? _setLineAlerts : null,
                ),
              if (push.isAvailable)
                PushTestTile(push: push)
              else
                const ListTile(leading: Icon(Icons.notifications_off), title: Text('ยังไม่ได้ตั้งค่าแจ้งเตือน'), subtitle: Text('เสียงจะดังเฉพาะตอนเปิดแอปค้างไว้')),
            ],
          ),
        ],
      ),
    );
  }
}
