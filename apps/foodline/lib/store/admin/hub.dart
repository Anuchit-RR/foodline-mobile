/// The "จัดการ" tab: one row per subject, in plain words. Selling and the menu have their own tabs,
/// so nothing here repeats them.
library;

import 'package:flutter/material.dart';
import 'package:foodline_core/foodline_core.dart';

import '../data/models.dart';
import '../features/settings_page.dart';
import '../features/common.dart';
import 'applications.dart';
import 'broadcast.dart';
import 'finance.dart';
import 'kiosk.dart';
import 'marketing.dart';
import 'platform.dart';
import 'riders.dart';
import 'sales.dart';
import 'sections.dart';
import 'staff.dart';
import 'stock.dart';
import 'system.dart';

/// A row of a menu: what it is called, what is inside, and where it goes.
typedef Entry = (bool allowed, IconData icon, String title, String about, Widget Function() page);

class MenuList extends StatelessWidget {
  const MenuList(this.entries, {super.key});
  final List<Entry> entries;

  @override
  Widget build(BuildContext context) {
    final shown = entries.where((e) => e.$1).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    return GroupCard(
      children: [
        for (final (_, icon, title, about, page) in shown)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            leading: IconBadge(icon, size: 48),
            title: Text(title, style: Theme.of(context).textTheme.titleMedium),
            subtitle: Text(about),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => openPage<void>(context, page()),
          ),
      ],
    );
  }
}

class MenuListPage extends StatelessWidget {
  const MenuListPage({super.key, required this.title, required this.entries});
  final String title;
  final List<Entry> entries;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: ListView(padding: const EdgeInsets.symmetric(vertical: 8), children: [MenuList(entries)]),
  );
}

class BackOffice extends StatelessWidget {
  const BackOffice({super.key, required this.shopId, required this.user});
  final int shopId;
  final AdminUser user;

  @override
  Widget build(BuildContext context) {
    final id = shopId;
    final owner = user.canEditStore;
    final attendance = user.can('attendance');
    final root = user.role == 'super_admin';
    final finance = user.can('finance') || user.can('finance_edit') || user.can('finance_admin');

    // A subject with several screens opens a short list of them.
    Entry group(IconData icon, String title, String about, List<Entry> inside) => (inside.any((e) => e.$1), icon, title, about, () => MenuListPage(title: title, entries: inside));
    // Two views of the same thing sit on one screen, switched at the bottom.
    Entry pair(IconData icon, String title, String about, List<Section> views) => (views.any((v) => v.$1), icon, title, about, () => SectionsPage(sections: views));

    return MenuList([
      group(Icons.bar_chart, 'รายงาน', 'ยอดขาย ลูกค้า รีวิว', [
        (user.can('dashboard'), Icons.bar_chart, 'ยอดขาย', 'กราฟและเมนูขายดี', () => SalesPage(shopId: id)),
        (user.can('dashboard'), Icons.insights, 'ลูกค้า', 'ลูกค้าประจำและลูกค้าที่หายไป', () => CustomerInsightPage(shopId: id)),
        (user.can('reviews'), Icons.star, 'รีวิว', 'คะแนนและความเห็น', () => ReviewsPage(shopId: id)),
      ]),
      group(Icons.local_offer, 'ลูกค้าและโปรโมชั่น', 'ส่วนลด แต้มสะสม ส่งข้อความ', [
        (owner && user.can('promotions'), Icons.local_offer, 'โปรโมชั่น', 'ลดราคาอัตโนมัติ', () => PromotionsPage(shopId: id)),
        (owner && user.can('promotions'), Icons.confirmation_number, 'คูปอง', 'โค้ดส่วนลดให้ลูกค้ากรอก', () => CouponsPage(shopId: id)),
        (owner && user.can('loyalty'), Icons.card_membership, 'สมาชิกและแต้ม', 'สะสมแต้มและของรางวัล', () => LoyaltyPage(shopId: id)),
        (owner && user.can('promotions'), Icons.campaign, 'ส่งข้อความหาลูกค้า', 'ประกาศข่าวทาง LINE', () => BroadcastPage(shopId: id)),
      ]),
      group(Icons.badge, 'พนักงาน', 'รายชื่อ ลงเวลา กะ วันลา', [
        pair(Icons.badge, 'รายชื่อพนักงาน', 'เพิ่ม แก้ไข ประเมินผล', [
          (owner && attendance, Icons.badge, 'รายชื่อ', () => EmployeesPage(shopId: id)),
          (owner && attendance, Icons.grade, 'ประเมินผล', () => EvaluationsPage(shopId: id)),
        ]),
        pair(Icons.schedule, 'เวลาเข้าออกงาน', 'ดู แก้ไข อนุมัติ', [
          (attendance, Icons.schedule, 'บันทึกเวลา', () => TimeRecordsPage(shopId: id)),
          (attendance, Icons.summarize, 'สรุปรายเดือน', () => TimeSummaryPage(shopId: id)),
        ]),
        pair(Icons.calendar_month, 'ตารางกะและวันลา', 'ใครทำวันไหน', [
          (attendance, Icons.calendar_month, 'กะทำงาน', () => ShiftsPage(shopId: id)),
          (attendance, Icons.beach_access, 'วันลา', () => LeavesPage(shopId: id)),
        ]),
        pair(Icons.tablet_android, 'จุดลงเวลา', 'เครื่องที่ร้านหรือ QR', [
          (user.can('kiosk'), Icons.tablet_android, 'ใช้เครื่องนี้', () => KioskPage(shopId: id)),
          (owner && attendance, Icons.qr_code_2, 'QR', () => CheckinQrPage(shopId: id)),
        ]),
      ]),
      (user.can('inventory'), Icons.inventory_2, 'สต๊อก', 'วัตถุดิบคงเหลือ', () => StockPage(shopId: id)),
      (finance, Icons.account_balance_wallet, 'การเงิน', 'รายรับ รายจ่าย กำไร', () => FinancePage(shopId: id)),
      pair(Icons.moped, 'การจัดส่ง', root ? 'งานส่ง ไรเดอร์ โซน' : 'ประวัติงานส่ง', [
        (user.can('orders'), Icons.history, 'ประวัติงาน', () => DeliveryJobsPage(shopId: id)),
        (root, Icons.sports_motorsports, 'ไรเดอร์', () => const RidersPage()),
        (root, Icons.map, 'โซน', () => const ZonesPage()),
      ]),
      (ShopSettingsPage.allows(user), Icons.settings, 'ตั้งค่าร้าน', 'ข้อมูลร้าน รับเงิน โต๊ะ เครื่องพิมพ์ แจ้งเตือน', () => ShopSettingsPage(shopId: id, user: user)),
      group(Icons.admin_panel_settings, 'ผู้ดูแลระบบ', 'ผู้ใช้ สาขา ใบสมัคร', [
        (root, Icons.how_to_reg, 'ใบสมัครใหม่', 'ร้านและไรเดอร์ที่รออนุมัติ', () => const ApplicationsPage()),
        (user.can('users'), Icons.manage_accounts, 'ผู้ใช้งาน', 'ใครเข้าระบบได้และทำอะไรได้', () => const UsersPage()),
        pair(Icons.store, 'ร้านทั้งหมด', 'เพิ่ม ลบ และเวลาของระบบ', [(root, Icons.add_business, 'ร้าน', () => const ShopsPage()), (root, Icons.timer_outlined, 'เวลาระบบ', () => const CronPage())]),
        (user.can('audit_log'), Icons.history, 'บันทึกการใช้งาน', 'ใครทำอะไรเมื่อไร', () => AuditLogPage(shopId: id)),
      ]),
    ]);
  }
}
