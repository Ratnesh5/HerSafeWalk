import 'dart:async';

import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import '../models/location_point.dart';

class LocationService {
  LocationService._();
  static final LocationService instance = LocationService._();

  StreamSubscription<Position>? _positionSub;
  final StreamController<LocationPoint> _pointController =
      StreamController<LocationPoint>.broadcast();

  Stream<LocationPoint> get locationStream => _pointController.stream;

  Future<bool> ensurePermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return false;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    return permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse;
  }

  Future<LocationPoint?> getCurrentLocation({bool resolveAddress = true}) async {
    final hasPerm = await ensurePermission();
    if (!hasPerm) return null;

    Position? pos;
    try {
      pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
    } catch (_) {
      pos = await Geolocator.getLastKnownPosition();
    }

    if (pos == null) return null;

    String? address;
    if (resolveAddress) {
      address = await reverseGeocode(pos.latitude, pos.longitude);
    }

    final point = LocationPoint(
      latitude: pos.latitude,
      longitude: pos.longitude,
      speedMps: pos.speed < 0 ? 0 : pos.speed,
      accuracy: pos.accuracy,
      address: address,
      timestamp: DateTime.now(),
    );
    _pointController.add(point);
    return point;
  }

  Future<void> startLiveTracking({int distanceFilterMeters = 5}) async {
    final hasPerm = await ensurePermission();
    if (!hasPerm) return;

    await _positionSub?.cancel();

    final settings = AndroidSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: distanceFilterMeters,
      intervalDuration: const Duration(seconds: 4),
      foregroundNotificationConfig: const ForegroundNotificationConfig(
        notificationTitle: 'HerSafeWalk Live Tracking Active',
        notificationText: 'Sharing real-time location for your safety',
        enableWakeLock: true,
      ),
    );

    _positionSub = Geolocator.getPositionStream(locationSettings: settings)
        .listen((pos) async {
      final point = LocationPoint(
        latitude: pos.latitude,
        longitude: pos.longitude,
        speedMps: pos.speed < 0 ? 0 : pos.speed,
        accuracy: pos.accuracy,
        timestamp: DateTime.now(),
      );
      _pointController.add(point);
    });
  }

  Future<void> stopLiveTracking() async {
    await _positionSub?.cancel();
    _positionSub = null;
  }

  Future<String?> reverseGeocode(double latitude, double longitude) async {
    try {
      final placemarks =
          await Geocoding().placemarkFromCoordinates(latitude, longitude);
      if (placemarks.isEmpty) return null;
      final p = placemarks.first;
      final parts = [
        p.street,
        p.subLocality,
        p.locality,
        p.administrativeArea,
        p.postalCode,
      ].where((e) => e != null && e.trim().isNotEmpty).toList();
      return parts.isEmpty ? null : parts.join(', ');
    } catch (_) {
      return null;
    }
  }

  void dispose() {
    _positionSub?.cancel();
    _pointController.close();
  }
}
