import 'package:foodline_core/foodline_core.dart';

import 'models.dart';

class RiderRepository {
  RiderRepository(this.api);
  final ApiClient api;

  Future<JobsView> jobs() async => JobsView.fromJson(asJson(await api.get('/api/rider-app/jobs')));
  Future<History> history() async => History.fromJson(asJson(await api.get('/api/rider-app/history')));
  Future<List<Zone>> zones() async => asJsonList(await api.get('/api/rider-app/zones')).map(Zone.fromJson).toList();

  Future<void> claim(int jobId) async => api.post('/api/rider-app/jobs/$jobId/claim');
  Future<void> decline(int jobId) async => api.post('/api/rider-app/jobs/$jobId/decline');
  Future<void> progress(int jobId, String action) async => api.post('/api/rider-app/jobs/$jobId/progress', {'action': action});
  Future<void> setOnline(bool online, int? zoneId) async => api.post('/api/rider-app/toggle-online', {'isOnline': online, 'zoneId': zoneId});

  /// Returns the new session token.
  Future<String> register(Json form) async => asString(asJson(await api.post('/api/rider-app/register', form))['token']);

  Future<void> deleteAccount(String password) async => api.delete('/api/rider-app/me', {'password': password});
}
