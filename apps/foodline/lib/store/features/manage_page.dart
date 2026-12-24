import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import '../../auth/social.dart';

import '../blocs/alarm_bloc.dart';
import '../admin/hub.dart';
import '../blocs/shop_bloc.dart';
import '../data/models.dart';
import '../data/store_repository.dart';
import 'categories_page.dart';
import 'common.dart';
import 'option_groups_page.dart';
import 'store_settings.dart';

class ManagePage extends StatefulWidget {
  const ManagePage({super.key, required this.shop, required this.user});
  final Shop shop;
  final AdminUser user;

  @override
  State<ManagePage> createState() => _ManagePageState();
}

class _ManagePageState extends State<ManagePage> {
  bool? _lineAlerts;

  @override
  void initState() {
    super.initState();
    context
        .read<StoreRepository>()
        .lineStaffAlerts(widget.shop.id)
        .then((v) {
          if (mounted) setState(() => _lineAlerts = v);
        })
        .catchError((_) {});
  }

  Future<void> _setLineAlerts(bool on) async {
    if (!on && !context.read<PushService>().isAvailable) return showMessage(context, 'แอปนี้ยังรับแจ้งเตือนไม่ได้ จึงยังปิด LINE ไม่ได้');
    try {
      await context.read<StoreRepository>().setLineStaffAlerts(widget.shop.id, on);
      if (mounted) setState(() => _lineAlerts = on);
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final auth = context.read<AuthBloc<AdminUser>>();
    final api = context.read<StoreRepository>().api;
    final ok = await confirm(context, title: 'ลบบัญชีถาวร?', body: 'บัญชีเข้าสู่ระบบและรูปยืนยันตัวตนจะถูกลบ กู้คืนไม่ได้ (ข้อมูลการขายของร้านยังอยู่)', ok: 'ลบบัญชี', danger: true);
    if (!ok) return;
    try {
      await api.delete('/api/mobile/account');
      auth.add(AuthLogoutRequested(message: 'ลบบัญชีเรียบร้อยแล้ว'));
    } on ApiException catch (e) {
      if (context.mounted) showMessage(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final shop = widget.shop;
    final push = context.read<PushService>();
    final shops = context.watch<ShopBloc>().state.shops;
    return Scaffold(
      appBar: AppBar(title: const Text('จัดการร้าน')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          HeroCard(
            child: Row(
              children: [
                const Icon(Icons.storefront, size: 34),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        shop.name,
                        style: TextStyle(color: Brand.of(context).onHero, fontSize: 20, fontWeight: FontWeight.w700),
                      ),
                      Text('${user.name} · ${user.email}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                if (shops.length > 1)
                  PopupMenuButton<int>(
                    tooltip: 'สลับร้าน',
                    icon: const Icon(Icons.swap_horiz),
                    onSelected: (id) => context.read<ShopBloc>().add(ShopSelected(id)),
                    itemBuilder: (_) => [for (final s in shops) PopupMenuItem(value: s.id, child: Text(s.name))],
                  ),
              ],
            ),
          ),
          BackOffice(shopId: shop.id, user: user),
          if (user.can('stores') && user.canEditStore) ...[const SectionTitle('ตั้งค่าร้าน'), StoreSettingsCard(shopId: shop.id)],
          if (user.canEditStore && (user.can('categories') || user.can('option_groups'))) ...[
            const SectionTitle('โครงสร้างเมนู'),
            GroupCard(
              children: [
                if (user.can('categories'))
                  ListTile(
                    leading: const IconBadge(Icons.category),
                    title: const Text('หมวดหมู่เมนู'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => openPage<void>(context, CategoriesPage(shopId: shop.id)),
                  ),
                if (user.can('option_groups'))
                  ListTile(
                    leading: const IconBadge(Icons.tune),
                    title: const Text('กลุ่มตัวเลือก'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => openPage<void>(context, OptionGroupsPage(shopId: shop.id)),
                  ),
              ],
            ),
          ],
          const SectionTitle('การแจ้งเตือน'),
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
          const SectionTitle('บัญชี'),
          GroupCard(
            children: [
              SocialLinks(kind: 'store', api: context.read<StoreRepository>().api),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('ออกจากระบบ'),
                onTap: () async {
                  final auth = context.read<AuthBloc<AdminUser>>();
                  if (await confirm(context, title: 'ออกจากระบบ?', body: 'เครื่องนี้จะไม่ได้รับแจ้งเตือนอีก')) auth.add(AuthLogoutRequested());
                },
              ),
              if (user.role != 'super_admin')
                ListTile(
                  leading: Icon(Icons.delete_forever, color: Theme.of(context).colorScheme.error),
                  title: const Text('ลบบัญชี'),
                  onTap: () => _deleteAccount(context),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
