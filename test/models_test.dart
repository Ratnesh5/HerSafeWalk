import 'package:flutter_test/flutter_test.dart';
import 'package:hersafewalk/models/location_point.dart';
import 'package:hersafewalk/models/safe_place.dart';
import 'package:hersafewalk/models/sos_event.dart';
import 'package:hersafewalk/models/trusted_contact.dart';
import 'package:hersafewalk/services/cloud_tracking_service.dart';
import 'package:hersafewalk/services/safe_places_service.dart';

void main() {
  group('TrustedContact', () {
    test('serializes to and from SQLite map', () {
      final now = DateTime(2026, 12, 5, 12, 0);
      final contact = TrustedContact(
        id: 1,
        name: 'Asha',
        phone: '+919876543210',
        relationship: 'Sister',
        isPrimary: true,
        createdAt: now,
      );

      final map = contact.toMap();
      final restored = TrustedContact.fromMap(map);

      expect(restored.id, 1);
      expect(restored.name, 'Asha');
      expect(restored.phone, '+919876543210');
      expect(restored.relationship, 'Sister');
      expect(restored.isPrimary, isTrue);
      expect(restored.createdAt, now);
    });
  });

  group('SosEvent', () {
    test('maps trigger sources and serializes cleanly', () {
      final event = SosEvent(
        triggerSource: SosTriggerSource.inactivityAlert,
        latitude: 28.6139,
        longitude: 77.2090,
        address: 'Connaught Place, New Delhi',
        contactsNotified: 3,
        status: 'sent',
        timestamp: DateTime(2026, 12, 5, 12, 30),
      );

      final restored = SosEvent.fromMap(event.toMap());
      expect(restored.triggerSource, SosTriggerSource.inactivityAlert);
      expect(restored.contactsNotified, 3);
      expect(restored.address, 'Connaught Place, New Delhi');
    });
  });

  group('LocationPoint', () {
    test('builds valid Google Maps URL', () {
      final point = LocationPoint(
        latitude: 28.6139,
        longitude: 77.209,
        timestamp: DateTime.now(),
      );

      expect(
        point.googleMapsUrl,
        'https://www.google.com/maps/search/?api=1&query=28.6139,77.209',
      );
    });
  });

  group('SafePlace & Overpass parsing', () {
    test('formats distance and parses police/hospital elements sorted', () {
      final elements = [
        {
          'type': 'way',
          'id': 102,
          'center': {'lat': 28.625, 'lon': 77.215},
          'tags': {'amenity': 'hospital', 'name': 'City Hospital'},
        },
        {
          'type': 'node',
          'id': 101,
          'lat': 28.6145,
          'lon': 77.2095,
          'tags': {'amenity': 'police', 'name': 'Central Police Station'},
        },
      ];

      final places = SafePlacesService.instance.parseOverpassElements(
        elements: elements,
        originLat: 28.6139,
        originLng: 77.2090,
      );

      expect(places.length, 2);
      expect(places.first.name, 'Central Police Station');
      expect(places.first.category, SafePlaceCategory.police);
      expect(places.first.formattedDistance, endsWith('m'));
      expect(places.last.category, SafePlaceCategory.hospital);
      expect(places.last.formattedDistance, endsWith('km'));
    });
  });

  group('CloudTrackingService', () {
    test('builds shareable web viewer URL', () {
      final url = CloudTrackingService.instance.buildViewerUrl(
        dbUrl: 'https://demo-rtdb.firebaseio.com',
        sessionId: 'walk_abc123',
      );

      expect(url, contains('live_tracker.html'));
      expect(url, contains('session=walk_abc123'));
      expect(url, contains('demo-rtdb.firebaseio.com'));
    });
  });
}
