class LocationPoint {
  final double latitude;
  final double longitude;
  final double speedMps;
  final double accuracy;
  final String? address;
  final DateTime timestamp;

  const LocationPoint({
    required this.latitude,
    required this.longitude,
    this.speedMps = 0,
    this.accuracy = 0,
    this.address,
    required this.timestamp,
  });

  String get googleMapsUrl =>
      'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude';
}
