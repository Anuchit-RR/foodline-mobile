import 'package:flutter/material.dart';
import 'package:foodline_core/foodline_core.dart';

import '../data/models.dart';
import 'applications.dart';
import 'broadcast.dart';
import 'counter_order.dart';
import 'finance.dart';
import 'kit.dart';
import 'marketing.dart';
import 'riders.dart';
import 'staff.dart';
import 'stock.dart';
import 'system.dart';
import 'tables.dart';

/// The back office menu. Each entry follows the same permission key as the web dashboard.
class BackOffice extends StatelessWidget {
  const BackOffice({super.key, required this.shopId, required this.user});
  final int shopId;
  final AdminUser user;

  @override
  Widget build(BuildContext context) {
    final id = shopId;
    final owner = user.canEditStore;
    final groups = <String, List<(bool, IconData, String, Widget Function())>>{
      'งานหน้าร้าน': [
        (user.can('orders'), Icons.point_of_sale, 'สร้างออเดอร์หน้าร้าน', () => CounterOrderPage(shopId: id)),
        (user.can('tables'), Icons.table_restaurant, 'โต๊ะและ QR', () => TablesPage(shopId: id)),
        (user.can('orders'), Icons.moped, 'ประวัติงานจัดส่ง', () => DeliveryJobsPage(shopId: id)),
        (user.can('reviews'), Icons.star, 'รีวิวจากลูกค้า', () => ReviewsPage(shopId: id)),
      ],
      'การตลาด': [
        (owner && user.can('promotions'), Icons.local_offer, 'โปรโมชั่น', () => PromotionsPage(shopId: id)),
        (owner && user.can('promotions'), Icons.confirmation_number, 'คูปอง', () => CouponsPage(shopId: id)),
        (owner && user.can('loyalty'), Icons.card_membership, 'สมาชิกและแต้ม', () => LoyaltyPage(shopId: id)),
        (owner && user.can('promotions'), Icons.campaign, 'Broadcast', () => BroadcastPage(shopId: id)),
        (user.can('dashboard'), Icons.insights, 'วิเคราะห์ลูกค้า', () => CustomerInsightPage(shopId: id)),
      ],
      'พนักงาน': [
        (owner && user.can('attendance'), Icons.badge, 'รายชื่อพนักงาน', () => EmployeesPage(shopId: id)),
        (user.can('attendance'), Icons.schedule, 'บันทึกเวลาและอนุมัติ', () => TimeRecordsPage(shopId: id)),
        (user.can('attendance'), Icons.summarize, 'สรุปเวลารายเดือน', () => TimeSummaryPage(shopId: id)),
        (user.can('attendance'), Icons.calendar_month, 'กะทำงาน', () => ShiftsPage(shopId: id)),
        (user.can('attendance'), Icons.beach_access, 'วันลา', () => LeavesPage(shopId: id)),
        (owner && user.can('attendance'), Icons.grade, 'ประเมินผลงาน', () => EvaluationsPage(shopId: id)),
      ],
      'สต๊อกและการเงิน': [
        (user.can('inventory'), Icons.inventory_2, 'สต๊อกวัตถุดิบ', () => StockPage(shopId: id)),
        (user.can('finance') || user.can('finance_edit') || user.can('finance_admin'), Icons.account_balance_wallet, 'การเงินและรายงาน', () => FinancePage(shopId: id)),
      ],
      'ระบบ': [
        (user.role == 'super_admin', Icons.how_to_reg, 'ใบสมัครใหม่', () => const ApplicationsPage()),
        (user.role == 'super_admin', Icons.sports_motorsports, 'ไรเดอร์', () => const RidersPage()),
        (user.role == 'super_admin', Icons.map, 'โซนจัดส่ง', () => const ZonesPage()),
        (user.can('users'), Icons.manage_accounts, 'ผู้ใช้งานระบบ', () => const UsersPage()),
        (user.can('audit_log'), Icons.history, 'บันทึกการใช้งาน', () => AuditLogPage(shopId: id)),
      ],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final group in groups.entries)
          if (group.value.any((e) => e.$1)) ...[
            SectionTitle(group.key),
            IconGrid([
              for (final (allowed, icon, title, page) in group.value)
                if (allowed) (icon: icon, label: title, onTap: () => openPage<void>(context, page())),
            ]),
          ],
      ],
    );
  }
}
