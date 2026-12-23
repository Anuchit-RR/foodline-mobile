import 'package:dio/dio.dart';
import 'package:foodline_core/foodline_core.dart';

import 'models.dart';

class StoreRepository {
  StoreRepository(this.api, {Dio? uploader}) : _uploader = uploader ?? Dio();
  final ApiClient api;
  final Dio _uploader;

  Future<List<Shop>> shops() async => asJsonList(await api.get('/api/stores')).map(Shop.fromJson).toList();

  Future<OrdersView> orders(int storeId) async {
    final list = asJsonList(await api.get('/api/orders', query: {'storeId': storeId})).map(ShopOrder.fromJson).toList();
    DaySummary? summary;
    try {
      summary = DaySummary.fromJson(asJson(await api.get('/api/mobile/store/summary', query: {'storeId': storeId})));
    } on ApiException {
      summary = null; // the order list matters more than the header
    }
    return OrdersView(list, summary);
  }

  Future<void> setOrderStatus(int orderId, String status) async => api.patch('/api/orders/$orderId', {'status': status});
  Future<void> jobAction(int jobId, String action) async => api.patch('/api/delivery-jobs/$jobId', {'action': action});

  Future<List<Bill>> bills(int storeId) async => asJsonList(await api.get('/api/sessions', query: {'storeId': storeId})).map(Bill.fromJson).toList();
  Future<BillDetail> bill(int id) async => BillDetail.fromJson(asJson(await api.get('/api/sessions/$id')));
  Future<void> pay(int billId, String method, {String? slipUrl}) async => api.post('/api/sessions/$billId/pay', {'method': method, 'paymentSlipUrl': slipUrl});
  Future<void> clearBill(int billId, String reason) async => api.post('/api/sessions/$billId/cancel', {'reason': reason});

  Future<List<MenuEntry>> menus(int storeId) async => asJsonList(await api.get('/api/menus', query: {'storeId': storeId})).map(MenuEntry.fromJson).toList();
  Future<void> setAvailable(int menuId, bool available) async => api.patch('/api/menus/$menuId', {'isAvailable': available});

  Future<void> updateShop(int storeId, Json change) async => api.patch('/api/stores/$storeId', change);
  Future<bool> lineStaffAlerts(int storeId) async => asBool(asJson(await api.get('/api/stores/$storeId/app-settings'))['lineStaffAlerts'], true);
  Future<void> setLineStaffAlerts(int storeId, bool on) async => api.put('/api/stores/$storeId/app-settings', {'lineStaffAlerts': on});

  /// Same unsigned upload the web page uses.
  Future<String> uploadSlip(String path) async {
    final config = asJson(await api.get('/api/mobile/config'));
    final cloud = asStringOrNull(config['cloudinaryCloudName']);
    final preset = asStringOrNull(config['cloudinaryUploadPreset']);
    if (cloud == null || preset == null) throw const ApiException('ระบบยังไม่ได้ตั้งค่าอัปโหลดรูป', status: 500);
    try {
      final res = await _uploader.post<dynamic>(
        'https://api.cloudinary.com/v1_1/$cloud/image/upload',
        data: FormData.fromMap({'file': await MultipartFile.fromFile(path), 'upload_preset': preset}),
      );
      final url = asStringOrNull(asJson(res.data)['secure_url']);
      if (url == null) throw const ApiException('อัปโหลดรูปไม่สำเร็จ', status: 500);
      return url;
    } on DioException {
      throw const ApiException('อัปโหลดรูปไม่สำเร็จ ลองใหม่อีกครั้ง');
    }
  }
}
