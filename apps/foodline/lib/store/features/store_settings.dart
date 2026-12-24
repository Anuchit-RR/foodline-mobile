import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:foodline_core/foodline_core.dart';

import 'common.dart';
import 'rounds_page.dart';
import 'settings_form_page.dart';

/// The same store settings as the web page "ร้านค้า", grouped for a phone.
class StoreSettingsCard extends StatelessWidget {
  const StoreSettingsCard({super.key, required this.shopId});
  final int shopId;

  @override
  Widget build(BuildContext context) {
    Widget row(IconData icon, String title, String subtitle, Widget page) => ListTile(
      leading: IconBadge(icon),
      title: Text(title),
      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => openPage<void>(context, page),
    );
    SettingsFormPage form(String title, List<SettingField> fields, {String? intro, String? Function(Json)? validate, List<Widget> Function(BuildContext, Json)? footer}) =>
        SettingsFormPage(shopId: shopId, title: title, fields: fields, intro: intro, validate: validate, footer: footer);

    return GroupCard(
      children: [
        row(
          Icons.storefront,
          'ข้อมูลร้าน',
          'ชื่อ รหัสร้าน คำอธิบาย ที่อยู่',
          form('ข้อมูลร้าน', const [
            SettingField('name', 'ชื่อร้าน', required: true),
            SettingField('code', 'รหัสร้าน', required: true, hint: 'ตัวอังกฤษ ตัวเลข และขีดกลาง'),
            SettingField('description', 'คำอธิบายร้าน', type: FieldType.multiline),
            SettingField('addressText', 'ที่อยู่ร้าน', type: FieldType.multiline),
          ]),
        ),
        row(
          Icons.room_service,
          'บริการที่เปิด',
          'นั่งทาน จัดส่ง รับหน้าร้าน สั่งแบบไม่ใช้ LINE',
          form(
            'บริการที่เปิด',
            const [
              SettingField('dineInEnabled', 'นั่งทานที่ร้าน', type: FieldType.toggle),
              SettingField('deliveryEnabled', 'จัดส่ง', type: FieldType.toggle, hint: 'ต้องตั้งตำแหน่งร้านและรัศมีก่อน'),
              SettingField('pickupEnabled', 'รับหน้าร้าน', type: FieldType.toggle),
              SettingField('guestOrderingEnabled', 'สแกน QR โต๊ะสั่งได้โดยไม่ใช้ LINE', type: FieldType.toggle),
            ],
            validate: (s) {
              if (!asBool(s['dineInEnabled']) && !asBool(s['deliveryEnabled']) && !asBool(s['pickupEnabled'])) return 'ต้องเปิดอย่างน้อย 1 บริการ';
              if (asBool(s['deliveryEnabled']) && (s['latitude'] == null || s['longitude'] == null || s['deliveryRadiusKm'] == null)) {
                return 'ตั้งตำแหน่งร้านและรัศมีที่หัวข้อ "จัดส่ง" ก่อน';
              }
              return null;
            },
          ),
        ),
        row(
          Icons.schedule,
          'เวลาเปิด-ปิด',
          'ใช้จำกัดเวลานัดรับและจัดส่ง',
          form('เวลาเปิด-ปิด', const [
            SettingField('openTime', 'เวลาเปิดร้าน', type: FieldType.time),
            SettingField('closeTime', 'เวลาปิดร้าน', type: FieldType.time),
          ], intro: 'ถ้าเปลี่ยนเวลาเปิด-ปิด ให้ปรับช่วงเวลาของงานตั้งเวลา (cron) บนเว็บด้วย'),
        ),
        row(
          Icons.location_on,
          'จัดส่ง',
          'ตำแหน่งร้าน รัศมี ค่าส่งด่วน',
          form(
            'จัดส่ง',
            const [
              SettingField('latitude', 'ละติจูด', type: FieldType.decimal, hint: 'เช่น 13.7563'),
              SettingField('longitude', 'ลองจิจูด', type: FieldType.decimal, hint: 'เช่น 100.5018'),
              SettingField('deliveryRadiusKm', 'รัศมีจัดส่ง (กม.)', type: FieldType.decimal, hint: 'ไม่เกิน 50'),
              SettingField('immediateDeliveryEnabled', 'เปิด "จัดส่งทันที"', type: FieldType.toggle),
              SettingField('immediateDeliveryFee', 'ค่าบริการจัดส่งทันที (บาท)', type: FieldType.integer),
            ],
            footer: (context, s) => [
              if (s['latitude'] != null && s['longitude'] != null)
                OutlinedButton.icon(
                  onPressed: () => openUrl('https://www.google.com/maps/search/?api=1&query=${s['latitude']},${s['longitude']}'),
                  icon: const Icon(Icons.map),
                  label: const Text('ดูตำแหน่งร้านบนแผนที่'),
                ),
            ],
          ),
        ),
        row(Icons.local_shipping, 'รอบจัดส่ง', 'กำหนดเวลาออกส่งแต่ละรอบ', RoundsPage(shopId: shopId)),
        row(
          Icons.account_balance,
          'การรับเงิน',
          'บัญชีธนาคารและ QR โอนเงิน',
          form('การรับเงิน', const [
            SettingField('bankName', 'ธนาคาร'),
            SettingField('bankAccountName', 'ชื่อบัญชี'),
            SettingField('bankAccountNumber', 'เลขที่บัญชี'),
            SettingField('bankQrCodeUrl', 'รูป QR รับเงิน', type: FieldType.image),
          ]),
        ),
        row(
          Icons.chat_bubble,
          'เชื่อมต่อ LINE',
          'LIFF, Messaging API, Webhook',
          form(
            'เชื่อมต่อ LINE',
            const [
              SettingField('lineLiffId', 'LIFF ID'),
              SettingField('lineChannelAccessToken', 'Channel Access Token', type: FieldType.secret, setFlag: 'hasChannelAccessToken'),
              SettingField('lineChannelSecret', 'Channel Secret', type: FieldType.secret, setFlag: 'hasChannelSecret'),
            ],
            footer: (context, s) => [
              _Status('ลงทะเบียนเจ้าของร้านใน LINE', asBool(s['hasOwnerRegistered'])),
              _Status('ลงทะเบียนกลุ่มรับออเดอร์', asBool(s['hasGroupRegistered'])),
              _Copy('LIFF Endpoint URL', '${AppConfig.apiBaseUrl}/liff/menu?storeId=$shopId'),
              _Copy('Webhook URL', '${AppConfig.apiBaseUrl}/api/line-webhook/$shopId'),
            ],
          ),
        ),
        row(Icons.star, 'รีวิว Google', 'ลิงก์ให้ลูกค้ารีวิวร้าน', form('รีวิว Google', const [SettingField('googleReviewUrl', 'ลิงก์รีวิว Google Maps', hint: 'ขึ้นต้นด้วย https://')])),
        row(
          Icons.badge,
          'การลงเวลา',
          'รัศมีเช็คอินและนาทีผ่อนผัน',
          form('การลงเวลา', const [
            SettingField('staffCheckinRadiusKm', 'รัศมีเช็คอินพนักงาน (กม.)', type: FieldType.decimal, hint: 'ไม่เกิน 1'),
            SettingField('dineInRadiusKm', 'รัศมีสั่งทานที่ร้าน (กม.)', type: FieldType.decimal, hint: 'ไม่เกิน 1'),
            SettingField('attendanceLateGraceMinutes', 'ผ่อนผันมาสาย (นาที)', type: FieldType.integer, hint: '0 - 120'),
          ]),
        ),
      ],
    );
  }
}

class _Status extends StatelessWidget {
  const _Status(this.label, this.done);
  final String label;
  final bool done;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        StatusPill(done ? 'เรียบร้อย' : 'ยังไม่ได้ทำ', color: done ? Brand.of(context).success : Brand.of(context).warning),
      ],
    ),
  );
}

class _Copy extends StatelessWidget {
  const _Copy(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: ListTile(
      title: Text(label),
      subtitle: Text(value),
      trailing: const Icon(Icons.copy),
      onTap: () async {
        await Clipboard.setData(ClipboardData(text: value));
        if (context.mounted) showMessage(context, 'คัดลอกแล้ว');
      },
    ),
  );
}
