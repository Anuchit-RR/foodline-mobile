import 'package:dio/dio.dart';
import 'package:foodline_core/foodline_core.dart';

/// Same unsigned upload the web pages use (slips, menu photos, bank QR, delivery photos).
Future<String> uploadToStore(ApiClient api, Dio uploader, String path) async {
  final config = asJson(await api.get('/api/mobile/config'));
  final cloud = asStringOrNull(config['cloudinaryCloudName']);
  final preset = asStringOrNull(config['cloudinaryUploadPreset']);
  if (cloud == null || preset == null) throw const ApiException('ระบบยังไม่ได้ตั้งค่าอัปโหลดรูป', status: 500);
  try {
    final res = await uploader.post<dynamic>('https://api.cloudinary.com/v1_1/$cloud/image/upload', data: FormData.fromMap({'file': await MultipartFile.fromFile(path), 'upload_preset': preset}));
    final url = asStringOrNull(asJson(res.data)['secure_url']);
    if (url == null) throw const ApiException('อัปโหลดรูปไม่สำเร็จ', status: 500);
    return url;
  } on DioException {
    throw const ApiException('อัปโหลดรูปไม่สำเร็จ ลองใหม่อีกครั้ง');
  }
}
