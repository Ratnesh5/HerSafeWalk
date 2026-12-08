import 'dart:convert';
import 'dart:io';

import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/safe_place.dart';

class SafePlacesFetchResult {
  final List<SafePlace> places;
  final bool fromCache;
  final String? error;

  const SafePlacesFetchResult({
    required this.places,
    required this.fromCache,
    this.error,
  });
}

class SafePlacesService {
  SafePlacesService._();
  static final SafePlacesService instance = SafePlacesService._();

  static const _cacheKey = 'cached_safe_places_v1';
  static const _overpassUrl = 'https://overpass-api.de/api/interpreter';

  Future<SafePlacesFetchResult> fetchNearbySafePlaces({
    required double latitude,
    required double longitude,
    int radiusMeters = 3000,
  }) async {
    final query = '''
[out:json][timeout:10];
(
  node["amenity"="police"](around:$radiusMeters,$latitude,$longitude);
  way["amenity"="police"](around:$radiusMeters,$latitude,$longitude);
  node["amenity"="hospital"](around:$radiusMeters,$latitude,$longitude);
  way["amenity"="hospital"](around:$radiusMeters,$latitude,$longitude);
);
out center 25;
''';

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);

    try {
      final request = await client.postUrl(Uri.parse(_overpassUrl));
      request.headers.set(HttpHeaders.userAgentHeader, 'HerSafeWalkApp/1.0');
      request.headers.contentType =
          ContentType('application', 'x-www-form-urlencoded', charset: 'utf-8');
      request.write('data=${Uri.encodeQueryComponent(query)}');

      final response =
          await request.close().timeout(const Duration(seconds: 12));
      if (response.statusCode != HttpStatus.ok) {
        return await _loadCache(
          latitude: latitude,
          longitude: longitude,
          fallbackError: 'Map service returned ${response.statusCode}',
        );
      }

      final body = await response.transform(utf8.decoder).join();
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      final elements = (decoded['elements'] as List<dynamic>? ?? []);

      final places = parseOverpassElements(
        elements: elements,
        originLat: latitude,
        originLng: longitude,
      );

      await _saveCache(places);
      return SafePlacesFetchResult(places: places, fromCache: false);
    } catch (_) {
      return _loadCache(
        latitude: latitude,
        longitude: longitude,
        fallbackError: 'Offline — showing cached nearby safe places',
      );
    } finally {
      client.close(force: true);
    }
  }

  List<SafePlace> parseOverpassElements({
    required List<dynamic> elements,
    required double originLat,
    required double originLng,
  }) {
    final results = <SafePlace>[];
    for (final raw in elements) {
      if (raw is! Map<String, dynamic>) continue;
      final tags = raw['tags'] as Map<String, dynamic>? ?? {};
      final amenity = tags['amenity'] as String?;
      if (amenity != 'police' && amenity != 'hospital') continue;

      final center = raw['center'] as Map<String, dynamic>?;
      final lat = (raw['lat'] as num?)?.toDouble() ??
          (center?['lat'] as num?)?.toDouble();
      final lon = (raw['lon'] as num?)?.toDouble() ??
          (center?['lon'] as num?)?.toDouble();
      if (lat == null || lon == null) continue;

      final category = amenity == 'police'
          ? SafePlaceCategory.police
          : SafePlaceCategory.hospital;
      final name = (tags['name'] as String?)?.trim();
      final distance = Geolocator.distanceBetween(originLat, originLng, lat, lon);

      results.add(
        SafePlace(
          id: '${raw['type']}_${raw['id']}',
          name: (name != null && name.isNotEmpty) ? name : category.label,
          category: category,
          latitude: lat,
          longitude: lon,
          distanceMeters: distance,
        ),
      );
    }

    results.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
    return results.take(20).toList();
  }

  Future<void> _saveCache(List<SafePlace> places) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(places.map((p) => p.toJson()).toList());
    await prefs.setString(_cacheKey, encoded);
  }

  Future<SafePlacesFetchResult> _loadCache({
    required double latitude,
    required double longitude,
    required String fallbackError,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw == null || raw.isEmpty) {
        return SafePlacesFetchResult(
          places: const [],
          fromCache: true,
          error: fallbackError,
        );
      }
      final list = jsonDecode(raw) as List<dynamic>;
      final places = list
          .whereType<Map<String, dynamic>>()
          .map(SafePlace.fromJson)
          .map((p) => SafePlace(
                id: p.id,
                name: p.name,
                category: p.category,
                latitude: p.latitude,
                longitude: p.longitude,
                distanceMeters: Geolocator.distanceBetween(
                  latitude,
                  longitude,
                  p.latitude,
                  p.longitude,
                ),
              ))
          .toList()
        ..sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));

      return SafePlacesFetchResult(
        places: places,
        fromCache: true,
        error: fallbackError,
      );
    } catch (_) {
      return SafePlacesFetchResult(
        places: const [],
        fromCache: true,
        error: fallbackError,
      );
    }
  }
}
