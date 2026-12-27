import 'package:flutter/material.dart';
import 'package:foodline_core/foodline_core.dart';
import 'package:geolocator/geolocator.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'kit.dart';

/// The poster staff scan to clock in (web: attendance → QR).
class CheckinQrPage extends StatelessWidget {
  const CheckinQrPage({super.key, required this.shopId});
  final int shopId;

  @override
  Widget build(BuildContext context) {
    final api = apiOf(context);
    return DataPage<Json>(
      title: 'QR ลงเวลา',
      load: () async => asJson(await api.get('/api/stores/$shopId/checkin-qr')),
      children: (context, data, list) {
        final token = asStringOrNull(data['token']);
        final url = '${AppConfig.apiBaseUrl}/staff/checkin?storeId=$shopId&qr=$token';
        return [
          if (token == null)
            const Empty('ยังไม่ได้สร้าง QR ของร้านนี้', icon: Icons.qr_code_2)
          else ...[
            Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: QrImageView(data: url, size: 260, backgroundColor: Colors.white),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24),
              child: Text('พนักงานสแกน QR นี้ที่ร้านเพื่อลงเวลา ห้ามส่งต่อรูปออกนอกร้าน', textAlign: TextAlign.center),
            ),
          ],
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton(
              onPressed: () => token == null
                  ? list.run('qr', () async => api.post('/api/stores/$shopId/checkin-qr'))
                  : list.confirmRun(context, 'qr', () async => api.post('/api/stores/$shopId/checkin-qr'), title: 'สร้าง QR ใหม่?', body: 'โปสเตอร์ที่พิมพ์ไว้เดิมจะใช้ไม่ได้ทันที', ok: 'สร้างใหม่'),
              child: Text(token == null ? 'สร้าง QR' : 'เปลี่ยน QR ใหม่'),
            ),
          ),
        ];
      },
    );
  }
}

/// A shared phone at the shop: tap your name, type your PIN, clocked in or out.
class KioskPage extends StatelessWidget {
  const KioskPage({super.key, required this.shopId});
  final int shopId;

  Future<Position?> _position() async {
    try {
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
      if (p == LocationPermission.denied || p == LocationPermission.deniedForever) return null;
      return await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(timeLimit: Duration(seconds: 8)));
    } catch (_) {
      return null;
    }
  }

  Future<void> _punch(BuildContext context, Json person) async {
    final api = apiOf(context);
    var done = '';
    await editForm(
      context,
      title: asString(person['displayName']),
      save: 'ลงเวลา',
      fields: const [F('pin', 'PIN', type: FType.password, required: true)],
      onSubmit: (v) async {
        final at = await _position();
        final result = asJson(
          await api.post('/api/attendance/kiosk-punch', {
            'storeId': shopId,
            asString(person['type']) == 'admin' ? 'adminId' : 'employeeId': asInt(person['id']),
            'pin': v['pin'],
            if (at != null) 'lat': at.latitude,
            if (at != null) 'lng': at.longitude,
          }),
        );
        done = asString(result['action']) == 'clock_out' ? 'ออกงานแล้ว' : 'เข้างานแล้ว';
      },
    );
    if (done.isNotEmpty && context.mounted) showMessage(context, '${asString(person['displayName'])} · $done');
  }

  @override
  Widget build(BuildContext context) => DataPage<Json>(
    title: 'เครื่องลงเวลา',
    load: () async => asJson(await apiOf(context).get('/api/attendance/kiosk-roster', query: {'storeId': shopId})),
    children: (context, data, list) {
      final people = [...asJsonList(data['employees']), ...asJsonList(data['admins'])];
      return [
        for (final p in people) Row2(leading: const Icon(Icons.person), title: asString(p['displayName']), subtitle: asStringOrNull(p['subtitle']), onTap: () => _punch(context, p)),
        if (people.isEmpty) const Empty('ยังไม่มีพนักงานที่ลงเวลาได้'),
      ];
    },
  );
}
