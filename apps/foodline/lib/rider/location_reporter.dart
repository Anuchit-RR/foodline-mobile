import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Sends the rider's position while a job is in hand, and at no other time.
class LocationReporter {
  LocationReporter(this.send);

  final Future<void> Function(int jobId, double lat, double lng) send;

  StreamSubscription<Position>? _positions;
  Timer? _timer;
  Position? _last;
  int? _jobId;

  /// Null stops reporting. Returns false when the rider has not allowed location.
  Future<bool> follow(int? jobId) async {
    if (jobId == _jobId) return true;
    await stop();
    _jobId = jobId;
    if (jobId == null) return true;
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever || !await Geolocator.isLocationServiceEnabled()) {
        _jobId = null;
        return false;
      }
      // the job may have ended while the question was on screen
      if (_jobId != jobId) return true;
      _positions = Geolocator.getPositionStream(locationSettings: _settings).listen((p) {
        final first = _last == null;
        _last = p;
        if (first) _report();
      }, onError: (Object _) {});
      _timer = Timer.periodic(const Duration(seconds: 20), (_) => _report());
      return true;
    } catch (e) {
      debugPrint('location: $e');
      _jobId = null;
      return false;
    }
  }

  Future<void> _report() async {
    final job = _jobId, at = _last;
    if (job == null || at == null) return;
    try {
      await send(job, at.latitude, at.longitude);
    } catch (_) {
      // the next tick tries again
    }
  }

  Future<void> stop() async {
    _jobId = null;
    _last = null;
    _timer?.cancel();
    await _positions?.cancel();
    _positions = null;
  }

  /// Android keeps it going with a visible notification; iOS shows its blue indicator.
  LocationSettings get _settings => switch (defaultTargetPlatform) {
    TargetPlatform.android => AndroidSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 20,
      foregroundNotificationConfig: const ForegroundNotificationConfig(notificationTitle: 'กำลังส่งงาน', notificationText: 'ร้านและลูกค้าเห็นตำแหน่งของคุณจนกว่าจะส่งเสร็จ'),
    ),
    TargetPlatform.iOS => AppleSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 20,
      allowBackgroundLocationUpdates: true,
      showBackgroundLocationIndicator: true,
      pauseLocationUpdatesAutomatically: false,
    ),
    _ => const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 20),
  };
}
