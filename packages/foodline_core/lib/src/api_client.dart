import 'dart:async';

import 'package:dio/dio.dart';

import 'token_store.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.status});

  /// Already written for people (the server answers in Thai).
  final String message;

  /// HTTP status, or null when the server was never reached.
  final int? status;

  bool get isOffline => status == null;
  bool get isUnauthorized => status == 401;

  @override
  String toString() => message;
}

/// Talks to the Foodline web backend: `{success, data, message}` envelopes, Bearer token.
class ApiClient {
  ApiClient({required String baseUrl, required this.tokens, Dio? dio}) : _dio = dio ?? Dio() {
    _dio.options
      ..baseUrl = baseUrl
      ..connectTimeout = const Duration(seconds: 10)
      ..receiveTimeout = const Duration(seconds: 20)
      ..sendTimeout = const Duration(seconds: 30)
      ..headers['x-foodline-client'] = 'mobile'
      ..validateStatus = (_) => true;
  }

  final Dio _dio;
  final TokenStore tokens;
  final _expired = StreamController<void>.broadcast();

  /// Fires when the server says the stored session is no longer good.
  Stream<void> get sessionExpired => _expired.stream;

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) => _send('GET', path, query: query);
  Future<dynamic> post(String path, [Object? body]) => _send('POST', path, body: body ?? const {});
  Future<dynamic> put(String path, Object body) => _send('PUT', path, body: body);
  Future<dynamic> patch(String path, Object body) => _send('PATCH', path, body: body);
  Future<dynamic> delete(String path, [Object? body]) => _send('DELETE', path, body: body);

  Future<dynamic> _send(String method, String path, {Object? body, Map<String, dynamic>? query}) async {
    final token = await tokens.read();
    final Response<dynamic> res;
    try {
      res = await _dio.request<dynamic>(
        path,
        data: body,
        queryParameters: query,
        options: Options(method: method, headers: {if (token != null) 'Authorization': 'Bearer $token'}),
      );
    } on DioException {
      throw const ApiException('เชื่อมต่อเซิร์ฟเวอร์ไม่ได้ ตรวจสอบอินเทอร์เน็ตแล้วลองใหม่');
    }
    final status = res.statusCode ?? 0;
    final json = res.data;
    if (json is Map && json['success'] == true) return json['data'];
    final message = json is Map && json['message'] is String ? json['message'] as String : 'เกิดข้อผิดพลาด ($status)';
    // A 401 on the sign-in form itself means "wrong password", not "session over".
    if (status == 401 && token != null && !path.endsWith('/login')) _expired.add(null);
    throw ApiException(message, status: status);
  }
}
