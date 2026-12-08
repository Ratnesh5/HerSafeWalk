import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../models/location_point.dart';
import 'preferences_service.dart';

class CloudTrackingService {
  CloudTrackingService._();
  static final CloudTrackingService instance = CloudTrackingService._();

  static const _viewerBaseUrl =
      'https://ratnesh5.github.io/HerSafeWalk/live_tracker.html';

  String? _activeSessionId;
  String? get activeSessionId => _activeSessionId;

  String startNewSession() {
    const chars = 'abcdefghjkmnpqrstuvwxyz23456789';
    final rand = Random.secure();
    final suffix =
        List.generate(8, (_) => chars[rand.nextInt(chars.length)]).join();
    _activeSessionId = 'walk_$suffix';
    return _activeSessionId!;
  }

  Future<String?> getShareableTrackingUrl() async {
    final dbUrl = await PreferencesService.instance.getFirebaseDbUrl();
    if (dbUrl.isEmpty || _activeSessionId == null) return null;
    return buildViewerUrl(dbUrl: dbUrl, sessionId: _activeSessionId!);
  }

  String buildViewerUrl({
    required String dbUrl,
    required String sessionId,
  }) {
    final uri = Uri.parse(_viewerBaseUrl).replace(
      queryParameters: {
        'db': dbUrl,
        'session': sessionId,
      },
    );
    return uri.toString();
  }

  /// Streams the user's current walk point to a Firebase Realtime Database
  /// REST endpoint if configured. Returns true when synced, false when
  /// offline or unconfigured (SOS SMS fallback continues independently).
  Future<bool> pushUpdate({
    required LocationPoint point,
    required List<LocationPoint> recentTrail,
    required bool isTracking,
    bool isSos = false,
  }) async {
    final dbUrl = await PreferencesService.instance.getFirebaseDbUrl();
    if (dbUrl.isEmpty) return false;

    final sessionId = _activeSessionId ?? startNewSession();
    final userName = await PreferencesService.instance.getUserName();
    final endpoint =
        Uri.parse('$dbUrl/hersafewalk_sessions/$sessionId.json');

    final trailSlice = recentTrail.length > 40
        ? recentTrail.sublist(recentTrail.length - 40)
        : recentTrail;

    final payload = jsonEncode({
      'userName': userName,
      'latitude': point.latitude,
      'longitude': point.longitude,
      'accuracy': point.accuracy,
      'speedMps': point.speedMps,
      'address': point.address,
      'isTracking': isTracking,
      'isSos': isSos,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
      'trail': trailSlice
          .map((p) => [p.latitude, p.longitude])
          .toList(),
    });

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 6);
    try {
      final req = await client.putUrl(endpoint);
      req.headers.contentType = ContentType.json;
      req.write(payload);
      final res = await req.close().timeout(const Duration(seconds: 8));
      await res.drain<void>();
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> markSessionEnded() async {
    final dbUrl = await PreferencesService.instance.getFirebaseDbUrl();
    final sessionId = _activeSessionId;
    if (dbUrl.isEmpty || sessionId == null) return;

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 5);
    try {
      final endpoint =
          Uri.parse('$dbUrl/hersafewalk_sessions/$sessionId.json');
      final req = await client.openUrl('PATCH', endpoint);
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({
        'isTracking': false,
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      }));
      final res = await req.close().timeout(const Duration(seconds: 6));
      await res.drain<void>();
    } catch (_) {
      // Offline when ending walk is expected and safe to ignore.
    } finally {
      client.close(force: true);
    }
  }
}
