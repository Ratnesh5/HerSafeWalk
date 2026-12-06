import 'package:permission_handler/permission_handler.dart';

class PermissionStatusSummary {
  final bool location;
  final bool sms;
  final bool contacts;
  final bool bluetooth;
  final bool notifications;

  const PermissionStatusSummary({
    required this.location,
    required this.sms,
    required this.contacts,
    required this.bluetooth,
    required this.notifications,
  });

  bool get allCoreGranted => location && sms;
}

class PermissionService {
  PermissionService._();
  static final PermissionService instance = PermissionService._();

  Future<PermissionStatusSummary> requestAllCorePermissions() async {
    final statuses = await [
      Permission.locationWhenInUse,
      Permission.sms,
      Permission.contacts,
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.notification,
    ].request();

    return PermissionStatusSummary(
      location: statuses[Permission.locationWhenInUse]?.isGranted ?? false,
      sms: statuses[Permission.sms]?.isGranted ?? false,
      contacts: statuses[Permission.contacts]?.isGranted ?? false,
      bluetooth: (statuses[Permission.bluetoothScan]?.isGranted ?? false) &&
          (statuses[Permission.bluetoothConnect]?.isGranted ?? false),
      notifications: statuses[Permission.notification]?.isGranted ?? false,
    );
  }

  Future<PermissionStatusSummary> checkSummary() async {
    try {
      return PermissionStatusSummary(
        location: await Permission.locationWhenInUse.isGranted,
        sms: await Permission.sms.isGranted,
        contacts: await Permission.contacts.isGranted,
        bluetooth: (await Permission.bluetoothScan.isGranted) &&
            (await Permission.bluetoothConnect.isGranted),
        notifications: await Permission.notification.isGranted,
      );
    } catch (_) {
      return const PermissionStatusSummary(
        location: false,
        sms: false,
        contacts: false,
        bluetooth: false,
        notifications: false,
      );
    }
  }
}
