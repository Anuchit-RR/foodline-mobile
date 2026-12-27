import 'package:equatable/equatable.dart';
import 'package:foodline_core/foodline_core.dart';

class Zone extends Equatable {
  const Zone(this.id, this.name);
  factory Zone.fromJson(Json j) => Zone(asInt(j['id']), asString(j['name']));
  final int id;
  final String name;
  @override
  List<Object?> get props => [id, name];
}

class Rider extends Equatable {
  const Rider({
    required this.id,
    required this.name,
    required this.phone,
    required this.status,
    required this.isOnline,
    required this.zones,
    this.currentZoneId,
    this.suspendedReason,
    this.completedJobs = 0,
    this.totalFee = 0,
    this.social = false,
  });

  factory Rider.fromJson(Json j) => Rider(
    id: asInt(j['id']),
    name: asString(j['displayName']),
    phone: asString(j['phone']),
    status: asString(j['status']),
    isOnline: asBool(j['isOnline']),
    currentZoneId: j['currentZoneId'] == null ? null : asInt(j['currentZoneId']),
    suspendedReason: asStringOrNull(j['suspendedReason']),
    zones: asJsonList(j['zones']).map(Zone.fromJson).toList(),
    completedJobs: asInt(j['completedJobs']),
    totalFee: asInt(j['totalDeliveryFee']),
    social: asBool(j['social']),
  );

  final int id;
  final String name;
  final String phone;
  final String status;
  final bool isOnline;
  final int? currentZoneId;
  final String? suspendedReason;
  final List<Zone> zones;

  /// Signed in with Google, LINE and so on, so may not have a password.
  final bool social;
  final int completedJobs;
  final int totalFee;

  bool get isActive => status == 'active';

  @override
  List<Object?> get props => [id, name, phone, status, isOnline, currentZoneId, suspendedReason, zones, completedJobs, totalFee];
}

class Offer extends Equatable {
  const Offer({required this.jobId, required this.storeName, required this.address, required this.fee, this.distanceKm, this.itemCount = 0, this.zoneName, this.sentAt});

  factory Offer.fromJson(Json j) => Offer(
    jobId: asInt(j['jobId']),
    storeName: asString(j['storeName']),
    address: asString(j['address'], '-'),
    fee: asInt(j['fee']),
    distanceKm: asDouble(j['distanceKm']),
    itemCount: asInt(j['itemCount']),
    zoneName: asStringOrNull(j['zoneName']),
    sentAt: asDate(j['sentAt']),
  );

  final int jobId;
  final String storeName;
  final String address;
  final int fee;
  final double? distanceKm;
  final int itemCount;
  final String? zoneName;
  final DateTime? sentAt;

  @override
  List<Object?> get props => [jobId, storeName, address, fee, distanceKm, itemCount, zoneName, sentAt];
}

class JobItem extends Equatable {
  const JobItem(this.name, this.qty, this.remark);
  final String name;
  final int qty;
  final String? remark;
  @override
  List<Object?> get props => [name, qty, remark];
}

/// Where a job is in its life, and what the rider does next.
enum JobStep {
  claimed('claimed', 'arrived', 'ไปรับอาหารที่ร้าน', 'เลื่อนเมื่อถึงร้านแล้ว'),
  atStore('arrived_at_store', 'picked_up', 'ตรวจอาหารแล้วรับของ', 'เลื่อนเมื่อรับอาหารแล้ว'),
  pickedUp('picked_up', 'delivered', 'ไปส่งลูกค้า', 'เลื่อนเมื่อส่งสำเร็จ');

  const JobStep(this.status, this.action, this.title, this.swipeLabel);
  final String status;
  final String action;
  final String title;
  final String swipeLabel;

  static JobStep parse(String s) => values.firstWhere((v) => v.status == s, orElse: () => claimed);
}

class ActiveJob extends Equatable {
  const ActiveJob({
    required this.id,
    required this.step,
    required this.orderId,
    required this.storeName,
    required this.fee,
    required this.total,
    required this.items,
    this.storeAddress,
    this.storeLat,
    this.storeLng,
    this.address,
    this.lat,
    this.lng,
    this.customerName,
    this.customerPhone,
    this.remark,
    this.hasProof = false,
  });

  factory ActiveJob.fromJson(Json j) {
    final store = asJson(j['store']);
    final order = asJson(j['order']);
    return ActiveJob(
      id: asInt(j['id']),
      step: JobStep.parse(asString(j['status'])),
      orderId: asInt(order['id']),
      storeName: asString(store['name']),
      storeAddress: asStringOrNull(store['addressText']),
      storeLat: asDouble(store['latitude']),
      storeLng: asDouble(store['longitude']),
      address: asStringOrNull(order['address']),
      lat: asDouble(order['deliveryLatitude']),
      lng: asDouble(order['deliveryLongitude']),
      fee: asInt(order['deliveryFee']),
      total: asInt(order['totalAmount']),
      customerName: asStringOrNull(order['customerName']),
      customerPhone: asStringOrNull(order['customerPhone']),
      remark: asStringOrNull(order['remark']),
      hasProof: asStringOrNull(j['proofImageUrl']) != null,
      items: asJsonList(order['items']).map((i) => JobItem(asString(i['name']), asInt(i['qty']), asStringOrNull(i['remark']))).toList(),
    );
  }

  final int id;
  final JobStep step;
  final int orderId;
  final String storeName;
  final String? storeAddress;
  final double? storeLat;
  final double? storeLng;
  final String? address;
  final double? lat;
  final double? lng;
  final int fee;
  final int total;
  final String? customerName;
  final String? customerPhone;
  final String? remark;
  final bool hasProof;
  final List<JobItem> items;

  @override
  List<Object?> get props => [id, step, orderId, storeName, storeAddress, storeLat, storeLng, address, lat, lng, fee, total, customerName, customerPhone, remark, hasProof, items];
}

class JobsView extends Equatable {
  const JobsView({this.current, this.offers = const []});
  factory JobsView.fromJson(Json j) => JobsView(current: j['current'] == null ? null : ActiveJob.fromJson(asJson(j['current'])), offers: asJsonList(j['offers']).map(Offer.fromJson).toList());
  final ActiveJob? current;
  final List<Offer> offers;
  @override
  List<Object?> get props => [current, offers];
}

class Delivered extends Equatable {
  const Delivered(this.orderId, this.storeName, this.address, this.fee, this.at);
  final int orderId;
  final String storeName;
  final String address;
  final int fee;
  final DateTime? at;
  @override
  List<Object?> get props => [orderId, storeName, address, fee, at];
}

class History extends Equatable {
  const History({required this.todayJobs, required this.todayFee, required this.weekJobs, required this.weekFee, required this.jobs});

  factory History.fromJson(Json j) {
    final today = asJson(j['today']);
    final week = asJson(j['last7Days']);
    return History(
      todayJobs: asInt(today['jobs']),
      todayFee: asInt(today['fee']),
      weekJobs: asInt(week['jobs']),
      weekFee: asInt(week['fee']),
      jobs: asJsonList(j['jobs']).map((d) => Delivered(asInt(d['orderId']), asString(d['storeName']), asString(d['address'], '-'), asInt(d['fee']), asDate(d['deliveredAt']))).toList(),
    );
  }

  final int todayJobs;
  final int todayFee;
  final int weekJobs;
  final int weekFee;
  final List<Delivered> jobs;

  @override
  List<Object?> get props => [todayJobs, todayFee, weekJobs, weekFee, jobs];
}
