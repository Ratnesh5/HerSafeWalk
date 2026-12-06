import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../models/location_point.dart';
import '../models/sos_event.dart';
import '../models/trusted_contact.dart';
import '../services/database_service.dart';
import '../services/iot_ble_service.dart';
import '../services/location_service.dart';
import '../services/notification_service.dart';
import '../services/preferences_service.dart';
import '../services/sos_service.dart';

class SafetyProvider extends ChangeNotifier {
  final DatabaseService _db = DatabaseService.instance;
  final LocationService _location = LocationService.instance;
  final SosService _sos = SosService.instance;
  final IotBleService _iot = IotBleService.instance;
  final PreferencesService _prefs = PreferencesService.instance;

  List<TrustedContact> contacts = [];
  List<SosEvent> sosHistory = [];
  LocationPoint? currentLocation;
  final List<LocationPoint> routePoints = [];

  bool isTracking = false;
  bool isSosCountdownActive = false;
  int sosCountdownRemaining = 0;
  SosTriggerSource? pendingSosSource;
  SosDispatchResult? lastSosResult;

  // Safe Walk Check-In Timer
  bool isWalkTimerActive = false;
  Duration walkTimerRemaining = Duration.zero;

  // IoT State
  IotConnectionState iotState = IotConnectionState.disconnected;
  int? iotBattery;
  List<ScanResult> scanResults = [];
  bool iotAutoSos = true;

  // Preferences
  String userName = 'HerSafeWalk User';
  String sosMessage = PreferencesService.defaultSosMessage;
  int sosCountdownSetting = 5;
  String emergencyHelpline = PreferencesService.defaultHelpline;

  Timer? _sosCountdownTimer;
  Timer? _walkTimer;
  StreamSubscription<LocationPoint>? _locSub;
  StreamSubscription<SosTriggerSource>? _iotTriggerSub;
  StreamSubscription<IotConnectionState>? _iotStateSub;
  StreamSubscription<int>? _iotBatterySub;
  StreamSubscription<List<ScanResult>>? _scanSub;

  Future<void> init() async {
    await refreshContacts();
    await refreshSosHistory();
    await loadSettings();

    _locSub = _location.locationStream.listen((point) {
      currentLocation = point;
      if (isTracking) {
        routePoints.add(point);
      }
      notifyListeners();
    });

    _iotStateSub = _iot.stateStream.listen((state) {
      iotState = state;
      notifyListeners();
    });

    _iotBatterySub = _iot.batteryStream.listen((bat) {
      iotBattery = bat;
      notifyListeners();
    });

    _scanSub = _iot.scanResultsStream.listen((results) {
      scanResults = results;
      notifyListeners();
    });

    _iotTriggerSub = _iot.sosTriggerStream.listen((source) {
      if (iotAutoSos) {
        triggerSosWithCountdown(source);
      }
    });

    // Fetch initial location quietly if permission already granted
    if (await _location.ensurePermission()) {
      currentLocation = await _location.getCurrentLocation(resolveAddress: false);
      notifyListeners();
    }
  }

  Future<void> loadSettings() async {
    userName = await _prefs.getUserName();
    sosMessage = await _prefs.getSosMessage();
    sosCountdownSetting = await _prefs.getSosCountdownSeconds();
    emergencyHelpline = await _prefs.getEmergencyHelpline();
    iotAutoSos = await _prefs.getIotAutoSos();
    notifyListeners();
  }

  Future<void> refreshContacts() async {
    contacts = await _db.getContacts();
    notifyListeners();
  }

  Future<void> addOrUpdateContact(TrustedContact contact) async {
    if (contact.id == null) {
      await _db.insertContact(contact);
    } else {
      await _db.updateContact(contact);
    }
    await refreshContacts();
  }

  Future<void> deleteContact(int id) async {
    await _db.deleteContact(id);
    await refreshContacts();
  }

  Future<void> refreshSosHistory() async {
    sosHistory = await _db.getSosEvents();
    notifyListeners();
  }

  Future<void> toggleLiveTracking() async {
    if (isTracking) {
      await _location.stopLiveTracking();
      isTracking = false;
    } else {
      routePoints.clear();
      final initial = await _location.getCurrentLocation(resolveAddress: false);
      if (initial != null) {
        currentLocation = initial;
        routePoints.add(initial);
      }
      await _location.startLiveTracking();
      isTracking = true;
    }
    notifyListeners();
  }

  Future<void> refreshCurrentLocation() async {
    currentLocation = await _location.getCurrentLocation();
    notifyListeners();
  }

  void startSafeWalkTimer(Duration duration) {
    _walkTimer?.cancel();
    walkTimerRemaining = duration;
    isWalkTimerActive = true;
    if (!isTracking) {
      toggleLiveTracking();
    }
    notifyListeners();

    _walkTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (walkTimerRemaining.inSeconds <= 1) {
        timer.cancel();
        isWalkTimerActive = false;
        walkTimerRemaining = Duration.zero;
        notifyListeners();
        triggerSosWithCountdown(SosTriggerSource.walkTimer);
      } else {
        walkTimerRemaining -= const Duration(seconds: 1);
        if (walkTimerRemaining.inSeconds == 60) {
          NotificationService.instance.showWalkReminder(
            title: 'Safe Walk Check-In',
            body: '1 minute left. Tap "I\'m Safe" if you have arrived.',
          );
        }
        notifyListeners();
      }
    });
  }

  void cancelSafeWalkTimer() {
    _walkTimer?.cancel();
    isWalkTimerActive = false;
    walkTimerRemaining = Duration.zero;
    notifyListeners();
  }

  void triggerSosWithCountdown(SosTriggerSource source) {
    if (isSosCountdownActive) return;

    if (sosCountdownSetting == 0) {
      triggerSosNow(source);
      return;
    }

    isSosCountdownActive = true;
    sosCountdownRemaining = sosCountdownSetting;
    pendingSosSource = source;
    notifyListeners();

    _sosCountdownTimer?.cancel();
    _sosCountdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (sosCountdownRemaining <= 1) {
        timer.cancel();
        isSosCountdownActive = false;
        final activeSource = pendingSosSource ?? source;
        pendingSosSource = null;
        notifyListeners();
        triggerSosNow(activeSource);
      } else {
        sosCountdownRemaining--;
        notifyListeners();
      }
    });
  }

  void cancelSosCountdown() {
    _sosCountdownTimer?.cancel();
    isSosCountdownActive = false;
    sosCountdownRemaining = 0;
    pendingSosSource = null;
    notifyListeners();
  }

  Future<SosDispatchResult> triggerSosNow(SosTriggerSource source) async {
    lastSosResult = await _sos.triggerSos(
      source: source,
      knownLocation: currentLocation,
    );
    await _iot.sendCommand('ACK');
    await refreshSosHistory();
    notifyListeners();
    return lastSosResult!;
  }

  Future<void> callPrimaryOrHelpline() async {
    await _sos.callEmergencyNumber();
  }

  // IoT Helpers
  Future<void> startBleScan() => _iot.startScan();
  Future<void> stopBleScan() => _iot.stopScan();
  Future<void> connectBleDevice(BluetoothDevice device) =>
      _iot.connectToDevice(device);
  Future<void> disconnectBle() => _iot.disconnect();
  Future<void> sendIotBuzzer(bool on) =>
      _iot.sendCommand(on ? 'BUZZ_ON' : 'BUZZ_OFF');
  void connectSimulatedIot() => _iot.connectSimulatedDevice();
  void simulateIotTrigger(SosTriggerSource source) =>
      _iot.simulateTrigger(source);

  @override
  void dispose() {
    _sosCountdownTimer?.cancel();
    _walkTimer?.cancel();
    _locSub?.cancel();
    _iotTriggerSub?.cancel();
    _iotStateSub?.cancel();
    _iotBatterySub?.cancel();
    _scanSub?.cancel();
    super.dispose();
  }
}
