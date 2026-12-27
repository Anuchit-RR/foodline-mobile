import 'package:dio/dio.dart';
import 'package:foodline_core/foodline_core.dart';

import '../../upload.dart';
import 'models.dart';

class RiderRepository {
  RiderRepository(this.api);
  final ApiClient api;
  final _uploader = Dio();

  Future<void> sendLocation(int jobId, double lat, double lng) async => api.post('/api/rider-app/jobs/$jobId/location', {'lat': lat, 'lng': lng});

  Future<void> addProof(int jobId, String path) async => api.post('/api/rider-app/jobs/$jobId/proof', {'url': await uploadToStore(api, _uploader, path)});

  Future<JobsView> jobs() async => JobsView.fromJson(asJson(await api.get('/api/rider-app/jobs')));
  Future<History> history() async => History.fromJson(asJson(await api.get('/api/rider-app/history')));
  Future<List<Zone>> zones() async => asJsonList(await api.get('/api/rider-app/zones')).map(Zone.fromJson).toList();

  Future<void> claim(int jobId) async => api.post('/api/rider-app/jobs/$jobId/claim');
  Future<void> decline(int jobId) async => api.post('/api/rider-app/jobs/$jobId/decline');
  Future<void> progress(int jobId, String action) async => api.post('/api/rider-app/jobs/$jobId/progress', {'action': action});
  Future<void> setOnline(bool online, int? zoneId) async => api.post('/api/rider-app/toggle-online', {'isOnline': online, 'zoneId': zoneId});

  Future<void> deleteAccount(Json proof) async => api.delete('/api/rider-app/me', proof);
}
