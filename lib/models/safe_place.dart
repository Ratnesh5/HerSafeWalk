enum SafePlaceCategory {
  police('police', 'Police Station'),
  hospital('hospital', 'Hospital');

  final String code;
  final String label;
  const SafePlaceCategory(this.code, this.label);

  static SafePlaceCategory fromCode(String code) {
    return SafePlaceCategory.values.firstWhere(
      (e) => e.code == code,
      orElse: () => SafePlaceCategory.police,
    );
  }
}

class SafePlace {
  final String id;
  final String name;
  final SafePlaceCategory category;
  final double latitude;
  final double longitude;
  final double distanceMeters;

  const SafePlace({
    required this.id,
    required this.name,
    required this.category,
    required this.latitude,
    required this.longitude,
    required this.distanceMeters,
  });

  String get formattedDistance {
    if (distanceMeters < 1000) {
      return '${distanceMeters.round()} m';
    }
    return '${(distanceMeters / 1000).toStringAsFixed(1)} km';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category.code,
        'latitude': latitude,
        'longitude': longitude,
        'distanceMeters': distanceMeters,
      };

  factory SafePlace.fromJson(Map<String, dynamic> json) {
    return SafePlace(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Safe Place',
      category: SafePlaceCategory.fromCode(json['category'] as String? ?? ''),
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      distanceMeters: (json['distanceMeters'] as num?)?.toDouble() ?? 0,
    );
  }
}
