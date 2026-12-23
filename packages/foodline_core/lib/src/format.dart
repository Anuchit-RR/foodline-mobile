import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

String baht(num v) => '฿${NumberFormat('#,##0').format(v)}';

String clock(DateTime? t) => t == null ? '-' : DateFormat('HH:mm').format(t);

String dayAndClock(DateTime? t) => t == null ? '-' : DateFormat('d/M HH:mm').format(t);

String timeAgo(DateTime? t, {DateTime? now}) {
  if (t == null) return '';
  final d = (now ?? DateTime.now()).difference(t);
  if (d.inMinutes < 1) return 'เมื่อสักครู่';
  if (d.inMinutes < 60) return '${d.inMinutes} นาทีที่แล้ว';
  if (d.inHours < 24) return '${d.inHours} ชม.ที่แล้ว';
  return dayAndClock(t);
}

Future<bool> callPhone(String phone) => launchUrl(Uri(scheme: 'tel', path: phone));

/// Turn-by-turn in Google Maps (or the browser). Falls back to the address text when there is no pin.
Future<bool> navigateTo({double? lat, double? lng, String? address}) {
  final destination = lat != null && lng != null ? '$lat,$lng' : (address ?? '');
  return launchUrl(
    Uri.https('www.google.com', '/maps/dir/', {'api': '1', 'destination': destination, 'travelmode': 'driving'}),
    mode: LaunchMode.externalApplication,
  );
}

Future<bool> openUrl(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
