import 'package:equatable/equatable.dart';
import 'package:foodline_core/foodline_core.dart';

class AdminUser extends Equatable {
  const AdminUser({required this.id, required this.email, required this.role, required this.name, this.permissions = const []});

  factory AdminUser.fromJson(Json j) => AdminUser(
    id: asInt(j['id']),
    email: asString(j['email']),
    role: asString(j['role']),
    name: asString(j['displayName'], asString(j['email'])),
    permissions: (j['navPermissions'] as List?)?.map((e) => '$e').toList() ?? const [],
  );

  final int id;
  final String email;
  final String role;
  final String name;
  final List<String> permissions;

  /// Same rule as the web dashboard: super admins have everything.
  bool can(String key) => role == 'super_admin' || permissions.contains(key);
  bool get canEditStore => role != 'store_staff';

  @override
  List<Object?> get props => [id, email, role, name, permissions];
}

class Shop extends Equatable {
  const Shop({required this.id, required this.name, required this.isOpen, required this.deliveryEnabled});
  factory Shop.fromJson(Json j) => Shop(id: asInt(j['id']), name: asString(j['name']), isOpen: asBool(j['isOpen']), deliveryEnabled: asBool(j['deliveryEnabled']));
  final int id;
  final String name;
  final bool isOpen;
  final bool deliveryEnabled;
  @override
  List<Object?> get props => [id, name, isOpen, deliveryEnabled];
}

class OrderLine extends Equatable {
  const OrderLine({this.id = 0, required this.name, required this.qty, required this.price, this.options = const [], this.remark, this.free = false});

  factory OrderLine.fromJson(Json j) => OrderLine(
    id: asInt(j['id']),
    name: asString(asJson(j['menu'])['name']),
    qty: asInt(j['qty']),
    price: asInt(j['calculatedPrice']),
    remark: asStringOrNull(j['remark']),
    free: asBool(j['isFreebie']),
    options: asJsonList(asJson(j['pricingDetailJson'])['selectedOptions']).map((o) => asString(o['name'])).toList(),
  );

  final int id;
  final String name;
  final int qty;
  final int price;
  final List<String> options;
  final String? remark;
  final bool free;

  @override
  List<Object?> get props => [id, name, qty, price, options, remark, free];
}

class RiderJob extends Equatable {
  const RiderJob({required this.id, required this.status, this.riderName, this.riderPhone, this.lat, this.lng, this.seenAt, this.proofUrl});

  factory RiderJob.fromJson(Json j) {
    final rider = asJson(j['rider']);
    return RiderJob(
      id: asInt(j['id']),
      status: asString(j['status']),
      riderName: asStringOrNull(rider['displayName']),
      riderPhone: asStringOrNull(rider['phone']),
      lat: asDouble(j['riderLat']),
      lng: asDouble(j['riderLng']),
      seenAt: asDate(j['riderLocationAt']),
      proofUrl: asStringOrNull(j['proofImageUrl']),
    );
  }

  final int id;
  final String status;
  final String? riderName;
  final String? riderPhone;
  final double? lat;
  final double? lng;
  final DateTime? seenAt;
  final String? proofUrl;

  bool get isSearching => status == 'broadcasting';
  bool get needsAttention => status == 'expired';
  bool get isOpen => !const ['delivered', 'cancelled'].contains(status);

  String get label => switch (status) {
    'broadcasting' => 'กำลังหาไรเดอร์',
    'claimed' => 'ไรเดอร์กำลังมาที่ร้าน',
    'arrived_at_store' => 'ไรเดอร์ถึงร้านแล้ว',
    'picked_up' => 'กำลังไปส่งลูกค้า',
    'delivered' => 'ส่งสำเร็จ',
    'expired' => 'ไม่มีไรเดอร์รับงาน',
    'cancelled' => 'ยกเลิกงานไรเดอร์แล้ว',
    _ => status,
  };

  @override
  List<Object?> get props => [id, status, riderName, riderPhone, lat, lng, seenAt, proofUrl];
}

class ShopOrder extends Equatable {
  const ShopOrder({
    required this.id,
    required this.status,
    required this.type,
    required this.total,
    required this.lines,
    this.createdAt,
    this.table,
    this.takeaway = false,
    this.address,
    this.lat,
    this.lng,
    this.scheduledAt,
    this.roundTime,
    this.remark,
    this.slipUrl,
    this.customer,
    this.phone,
    this.deliveryFee = 0,
    this.discount = 0,
    this.job,
  });

  factory ShopOrder.fromJson(Json j) => ShopOrder(
    id: asInt(j['id']),
    status: asString(j['status']),
    type: asString(j['orderType']),
    total: asInt(j['totalAmount']),
    createdAt: asDate(j['createdAt']),
    table: asStringOrNull(j['tableNumber']),
    takeaway: j['diningOption'] == 'takeaway',
    address: asStringOrNull(j['address']),
    lat: asDouble(j['deliveryLatitude']),
    lng: asDouble(j['deliveryLongitude']),
    scheduledAt: asDate(j['deliveryTime']),
    roundTime: asStringOrNull(asJson(j['deliveryRound'])['time']),
    remark: asStringOrNull(j['remark']),
    slipUrl: asStringOrNull(j['paymentSlipUrl']),
    customer: asStringOrNull(asJson(j['user'])['displayName']) ?? asStringOrNull(j['guestName']),
    phone: asStringOrNull(j['contactPhone']),
    deliveryFee: asInt(j['deliveryFee']),
    discount: asInt(j['discountTotal']),
    job: j['deliveryJob'] == null ? null : RiderJob.fromJson(asJson(j['deliveryJob'])),
    lines: asJsonList(j['items']).map(OrderLine.fromJson).toList(),
  );

  final int id;
  final String status;
  final String type;
  final int total;
  final DateTime? createdAt;
  final String? table;
  final bool takeaway;
  final String? address;
  final double? lat;
  final double? lng;
  final DateTime? scheduledAt;
  final String? roundTime;
  final String? remark;
  final String? slipUrl;
  final String? customer;
  final String? phone;
  final int deliveryFee;
  final int discount;
  final RiderJob? job;
  final List<OrderLine> lines;

  bool get isDelivery => type == 'delivery';
  bool get isDone => status == 'completed' || status == 'rejected';

  String get typeLabel => switch (type) {
    'delivery' => 'จัดส่ง',
    'pickup' => 'มารับเอง',
    _ => table == null ? 'ทานที่ร้าน' : 'โต๊ะ $table${takeaway ? ' · ใส่กล่อง' : ''}',
  };

  /// The next kitchen step, or null when there is none.
  (String status, String label)? get next => switch (status) {
    'pending' => ('accepted', 'รับออเดอร์'),
    'accepted' => ('preparing', 'เริ่มทำ'),
    'preparing' => ('ready', isDelivery ? 'พร้อมส่ง (เรียกไรเดอร์)' : 'พร้อมแล้ว'),
    'ready' => ('completed', isDelivery ? 'ปิดออเดอร์ (ส่งเอง)' : 'เสร็จสิ้น'),
    _ => null,
  };

  /// Closing by hand while a rider is wanted or on the way is unusual: it gets a quieter button and a question.
  bool get riderPending => job != null && (job!.isSearching || riderHasIt);

  bool get riderHasIt => job != null && const ['claimed', 'arrived_at_store', 'picked_up'].contains(job!.status);

  @override
  List<Object?> get props => [id, status, type, total, createdAt, table, takeaway, address, lat, lng, scheduledAt, roundTime, remark, slipUrl, customer, phone, deliveryFee, discount, job, lines];
}

class DaySummary extends Equatable {
  const DaySummary({required this.orders, required this.pending, this.sales});
  factory DaySummary.fromJson(Json j) => DaySummary(orders: asInt(j['orders']), pending: asInt(j['pending']), sales: j['sales'] == null ? null : asInt(j['sales']));
  final int orders;
  final int pending;
  final int? sales;
  @override
  List<Object?> get props => [orders, pending, sales];
}

class OrdersView extends Equatable {
  const OrdersView(this.orders, this.summary);
  final List<ShopOrder> orders;
  final DaySummary? summary;
  Set<int> get pendingIds => {
    for (final o in orders)
      if (o.status == 'pending') o.id,
  };
  @override
  List<Object?> get props => [orders, summary];
}

class Bill extends Equatable {
  const Bill({required this.id, this.shopId = 0, required this.status, required this.total, this.table, this.openedAt, this.orderCount = 0, this.stale = false});

  factory Bill.fromJson(Json j) => Bill(
    id: asInt(j['id']),
    shopId: asInt(j['storeId']),
    status: asString(j['status']),
    total: asInt(j['totalAmount']),
    table: asStringOrNull(j['tableNumber']),
    openedAt: asDate(j['openedAt']),
    orderCount: asInt(asJson(j['_count'])['orders']),
    stale: asBool(j['stale']),
  );

  final int id;
  final String status;
  final int shopId;
  final int total;
  final String? table;
  final DateTime? openedAt;
  final int orderCount;
  final bool stale;

  bool get wantsBill => status == 'bill_requested';
  bool get isOpen => status == 'open' || status == 'bill_requested';

  @override
  List<Object?> get props => [id, shopId, status, total, table, openedAt, orderCount, stale];
}

class BillDetail extends Equatable {
  const BillDetail(this.bill, this.lines);
  factory BillDetail.fromJson(Json j) => BillDetail(Bill.fromJson(j), [for (final o in asJsonList(j['orders'])) ...asJsonList(o['items']).map(OrderLine.fromJson)]);
  final Bill bill;
  final List<OrderLine> lines;
  @override
  List<Object?> get props => [bill, lines];
}

class MenuEntry extends Equatable {
  const MenuEntry({
    required this.id,
    required this.name,
    required this.price,
    required this.available,
    this.category,
    this.categoryId,
    this.description,
    this.imageUrl,
    this.pricingMode = 'flat',
    this.priceSteps = const [],
    this.optionGroupIds = const [],
    this.sortOrder = 0,
  });

  factory MenuEntry.fromJson(Json j) => MenuEntry(
    id: asInt(j['id']),
    name: asString(j['name']),
    price: asInt(j['basePrice']),
    available: asBool(j['isAvailable'], true),
    category: asStringOrNull(asJson(j['category'])['name']),
    categoryId: j['categoryId'] == null ? null : asInt(j['categoryId']),
    description: asStringOrNull(j['description']),
    imageUrl: asStringOrNull(j['imageUrl']),
    pricingMode: asString(j['pricingMode'], 'flat'),
    priceSteps: [for (final s in asJsonList(j['priceSteps'])) (qty: asInt(s['stepQty']), price: asInt(s['stepPrice']))],
    optionGroupIds: [for (final id in (j['optionGroupIds'] as List?) ?? const []) asInt(id)],
    sortOrder: asInt(j['sortOrder']),
  );
  final int id;
  final String name;
  final int price;
  final bool available;
  final String? category;
  final int? categoryId;
  final String? description;
  final String? imageUrl;
  final String pricingMode;
  final List<({int qty, int price})> priceSteps;
  final List<int> optionGroupIds;
  final int sortOrder;
  @override
  List<Object?> get props => [id, name, price, available, category, categoryId, description, imageUrl, pricingMode, priceSteps, optionGroupIds, sortOrder];
}

class MenuCategory extends Equatable {
  const MenuCategory({required this.id, required this.name, this.sortOrder = 0, this.menuCount = 0});
  factory MenuCategory.fromJson(Json j) => MenuCategory(id: asInt(j['id']), name: asString(j['name']), sortOrder: asInt(j['sortOrder']), menuCount: asInt(j['menuCount']));
  final int id;
  final String name;
  final int sortOrder;
  final int menuCount;
  @override
  List<Object?> get props => [id, name, sortOrder, menuCount];
}

class OptionItem extends Equatable {
  const OptionItem({this.id, required this.name, this.priceDelta = 0, this.available = true});
  factory OptionItem.fromJson(Json j) => OptionItem(id: asInt(j['id']), name: asString(j['name']), priceDelta: asInt(j['priceDelta']), available: asBool(j['isAvailable'], true));
  final int? id;
  final String name;
  final int priceDelta;
  final bool available;
  Json toJson(int order) => {'id': ?id, 'name': name, 'priceDelta': priceDelta, 'isAvailable': available, 'sortOrder': order};
  @override
  List<Object?> get props => [id, name, priceDelta, available];
}

class OptionGroup extends Equatable {
  const OptionGroup({required this.id, required this.name, this.required = false, this.min = 0, this.max = 1, this.items = const [], this.usedByMenus = 0});
  factory OptionGroup.fromJson(Json j) => OptionGroup(
    id: asInt(j['id']),
    name: asString(j['name']),
    required: asBool(j['isRequired']),
    min: asInt(j['minSelect']),
    max: asInt(j['maxSelect'], 1),
    items: asJsonList(j['items']).map(OptionItem.fromJson).toList(),
    usedByMenus: asInt(j['usedByMenus']),
  );
  final int id;
  final String name;
  final bool required;
  final int min;
  final int max;
  final List<OptionItem> items;
  final int usedByMenus;
  @override
  List<Object?> get props => [id, name, required, min, max, items, usedByMenus];
}
