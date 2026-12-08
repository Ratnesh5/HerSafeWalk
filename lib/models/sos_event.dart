enum SosTriggerSource {
  appButton('app_button', 'App SOS Button'),
  iotButton('iot_button', 'IoT Panic Button'),
  iotFall('iot_fall', 'IoT Fall / Impact Detected'),
  iotShake('iot_shake', 'IoT Shake Gesture'),
  walkTimer('walk_timer', 'Safe Walk Timer Expired'),
  inactivityAlert('inactivity_alert', 'Inactivity Check Unanswered');

  final String code;
  final String label;
  const SosTriggerSource(this.code, this.label);

  static SosTriggerSource fromCode(String code) {
    return SosTriggerSource.values.firstWhere(
      (e) => e.code == code,
      orElse: () => SosTriggerSource.appButton,
    );
  }
}

class SosEvent {
  final int? id;
  final SosTriggerSource triggerSource;
  final double? latitude;
  final double? longitude;
  final String address;
  final int contactsNotified;
  final String status;
  final DateTime timestamp;

  const SosEvent({
    this.id,
    required this.triggerSource,
    this.latitude,
    this.longitude,
    required this.address,
    required this.contactsNotified,
    required this.status,
    required this.timestamp,
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'trigger_source': triggerSource.code,
      'latitude': latitude,
      'longitude': longitude,
      'address': address,
      'contacts_notified': contactsNotified,
      'status': status,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory SosEvent.fromMap(Map<String, dynamic> map) {
    return SosEvent(
      id: map['id'] as int?,
      triggerSource:
          SosTriggerSource.fromCode(map['trigger_source'] as String? ?? ''),
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      address: (map['address'] as String?) ?? 'Location unavailable',
      contactsNotified: map['contacts_notified'] as int? ?? 0,
      status: (map['status'] as String?) ?? 'sent',
      timestamp: DateTime.tryParse(map['timestamp'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
