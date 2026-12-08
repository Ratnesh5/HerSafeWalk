import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/location_point.dart';
import '../models/sos_event.dart';
import '../models/trusted_contact.dart';
import 'cloud_tracking_service.dart';
import 'database_service.dart';
import 'location_service.dart';
import 'notification_service.dart';
import 'preferences_service.dart';

class SosDispatchResult {
  final bool success;
  final int contactsNotified;
  final bool usedComposerFallback;
  final String messageSent;
  final LocationPoint? location;

  const SosDispatchResult({
    required this.success,
    required this.contactsNotified,
    required this.usedComposerFallback,
    required this.messageSent,
    this.location,
  });
}

class SosService {
  SosService._();
  static final SosService instance = SosService._();

  static const MethodChannel _smsChannel =
      MethodChannel('com.hersafewalk.app/sms');

  Future<SosDispatchResult> triggerSos({
    required SosTriggerSource source,
    LocationPoint? knownLocation,
  }) async {
    final contacts = await DatabaseService.instance.getContacts();
    final location =
        knownLocation ?? await LocationService.instance.getCurrentLocation();
    final userName = await PreferencesService.instance.getUserName();
    final prefix = await PreferencesService.instance.getSosMessage();

    final address = location?.address ??
        (location != null
            ? '${location.latitude.toStringAsFixed(5)}, ${location.longitude.toStringAsFixed(5)}'
            : 'Location unavailable');

    final mapLink = location?.googleMapsUrl ?? 'Location unavailable';
    String? liveUrl;
    if (location != null) {
      final synced = await CloudTrackingService.instance.pushUpdate(
        point: location,
        recentTrail: [location],
        isTracking: true,
        isSos: true,
      );
      if (synced) {
        liveUrl = await CloudTrackingService.instance.getShareableTrackingUrl();
      }
    }

    final liveSuffix = liveUrl != null ? ' | Live Track: $liveUrl' : '';
    final fullMessage =
        '$prefix $mapLink$liveSuffix | Address: $address | From: $userName (${source.label})';

    var sentCount = 0;
    var usedFallback = false;

    if (contacts.isNotEmpty) {
      for (final contact in contacts) {
        final directOk = await _sendDirectSms(contact.phone, fullMessage);
        if (directOk) {
          sentCount++;
        }
      }

      if (sentCount == 0) {
        usedFallback = await _openSmsComposer(contacts, fullMessage);
        if (usedFallback) {
          sentCount = contacts.length;
        }
      }
    }

    final status = contacts.isEmpty
        ? 'no_contacts'
        : (sentCount > 0 ? 'sent' : 'failed');

    await DatabaseService.instance.insertSosEvent(
      SosEvent(
        triggerSource: source,
        latitude: location?.latitude,
        longitude: location?.longitude,
        address: address,
        contactsNotified: sentCount,
        status: status,
        timestamp: DateTime.now(),
      ),
    );

    await NotificationService.instance.showSosAlert(
      title: 'SOS Triggered (${source.label})',
      body: contacts.isEmpty
          ? 'No trusted contacts configured. Add contacts to send alerts.'
          : 'Alert dispatched to $sentCount trusted contact(s).',
    );

    return SosDispatchResult(
      success: sentCount > 0,
      contactsNotified: sentCount,
      usedComposerFallback: usedFallback,
      messageSent: fullMessage,
      location: location,
    );
  }

  Future<bool> _sendDirectSms(String phone, String message) async {
    try {
      final result = await _smsChannel.invokeMethod<bool>(
        'sendDirectSms',
        {'phone': phone, 'message': message},
      );
      return result ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<bool> _openSmsComposer(
    List<TrustedContact> contacts,
    String message,
  ) async {
    final recipients = contacts.map((c) => c.phone).join(';');
    final uri = Uri(
      scheme: 'sms',
      path: recipients,
      queryParameters: {'body': message},
    );
    if (await canLaunchUrl(uri)) {
      return launchUrl(uri);
    }
    return false;
  }

  Future<bool> callEmergencyNumber({String? overridePhone}) async {
    String? target = overridePhone;
    if (target == null || target.isEmpty) {
      final contacts = await DatabaseService.instance.getContacts();
      final primary = contacts.where((c) => c.isPrimary).toList();
      if (primary.isNotEmpty) {
        target = primary.first.phone;
      } else if (contacts.isNotEmpty) {
        target = contacts.first.phone;
      } else {
        target = await PreferencesService.instance.getEmergencyHelpline();
      }
    }

    final uri = Uri(scheme: 'tel', path: target);
    if (await canLaunchUrl(uri)) {
      return launchUrl(uri);
    }
    return false;
  }
}
