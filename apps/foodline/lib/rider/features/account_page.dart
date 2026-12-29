import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import '../../auth/social.dart';

import '../data/models.dart';
import '../data/rider_repository.dart';

class AccountPage extends StatelessWidget {
  const AccountPage({super.key, required this.rider});
  final Rider rider;

  Future<void> _delete(BuildContext context) async {
    final auth = context.read<AuthBloc<Rider>>();
    final repo = context.read<RiderRepository>();
    final ok = await confirm(context, title: 'ลบบัญชีถาวร?', body: 'ข้อมูลส่วนตัวจะถูกลบและกู้คืนไม่ได้', ok: 'ลบบัญชี', danger: true);
    if (!ok || !context.mounted) return;
    final answer = rider.social
        ? await askText(context, title: 'พิมพ์คำว่า ลบบัญชี เพื่อยืนยัน', ok: 'ลบบัญชี')
        : await askText(context, title: 'ใส่รหัสผ่านเพื่อยืนยัน', obscure: true, ok: 'ลบบัญชี');
    if (answer == null) return;
    try {
      await repo.deleteAccount(rider.social ? {'confirm': answer.trim()} : {'password': answer});
      auth.add(AuthLogoutRequested(message: 'ลบบัญชีเรียบร้อยแล้ว'));
    } on ApiException catch (e) {
      if (context.mounted) showMessage(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final push = context.read<PushService>();
    return Scaffold(
      appBar: AppBar(title: const Text('บัญชีของฉัน')),
      body: ListView(
        children: [
          ListTile(leading: const Icon(Icons.person), title: Text(rider.name), subtitle: Text(rider.phone)),
          ListTile(leading: const Icon(Icons.map), title: const Text('โซนที่รับงาน'), subtitle: Text(rider.zones.map((z) => z.name).join(', '))),
          ListTile(leading: const Icon(Icons.check_circle), title: const Text('ส่งสำเร็จทั้งหมด'), subtitle: Text('${rider.completedJobs} งาน · ${baht(rider.totalFee)}')),
          if (!push.isAvailable) const ListTile(leading: Icon(Icons.notifications_off), title: Text('แอปรุ่นนี้ยังไม่ได้ตั้งค่าแจ้งเตือน'), subtitle: Text('ต้องเปิดแอปค้างไว้จึงจะเห็นงานใหม่')),
          if (push.isAvailable) PushTestTile(push: push),
          ListTile(leading: const Icon(Icons.privacy_tip), title: const Text('นโยบายความเป็นส่วนตัว'), onTap: () => openUrl('${AppConfig.apiBaseUrl}/privacy')),
          ListTile(
            leading: const Icon(Icons.palette),
            title: const Text('หน้าตาแอพ'),
            subtitle: const Text('สี โหมดสว่าง/มืด ขนาดตัวอักษร'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const LookPage())),
          ),
          SocialLinks(kind: 'rider', api: context.read<RiderRepository>().api),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('ออกจากระบบ'),
            onTap: () async {
              final auth = context.read<AuthBloc<Rider>>();
              if (await confirm(context, title: 'ออกจากระบบ?')) auth.add(AuthLogoutRequested());
            },
          ),
          ListTile(
            leading: Icon(Icons.delete_forever, color: Theme.of(context).colorScheme.error),
            title: const Text('ลบบัญชี'),
            onTap: () => _delete(context),
          ),
        ],
      ),
    );
  }
}
