import 'package:flutter_test/flutter_test.dart';
import 'package:hersafewalk/models/location_point.dart';
import 'package:hersafewalk/models/sos_event.dart';
import 'package:hersafewalk/models/trusted_contact.dart';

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
        triggerSource: SosTriggerSource.iotButton,
        latitude: 28.6139,
        longitude: 77.2090,
        address: 'Connaught Place, New Delhi',
        contactsNotified: 3,
        status: 'sent',
        timestamp: DateTime(2026, 12, 5, 12, 30),
      );

      final restored = SosEvent.fromMap(event.toMap());
      expect(restored.triggerSource, SosTriggerSource.iotButton);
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
}
