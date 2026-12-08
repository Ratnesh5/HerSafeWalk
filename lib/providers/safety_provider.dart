import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:geolocator/geolocator.dart';

import '../models/location_point.dart';
import '../models/safe_place.dart';
import '../models/sos_event.dart';
import '../models/trusted_contact.dart';
import '../services/cloud_tracking_service.dart';
import '../services/database_service.dart';
import '../services/iot_ble_service.dart';
import '../services/location_service.dart';
import '../services/notification_service.dart';
import '../services/preferences_service.dart';
import '../services/safe_places_service.dart';
import '../services/sos_service.dart';

class SafetyProvider extends ChangeNotifier {
  final DatabaseService _db = DatabaseService.instance;
  final LocationService _location = LocationService.instance;
  final SosService _sos = SosService.instance;
  final IotBleService _iot = IotBleService.instance;
  final PreferencesService _prefs = PreferencesService.instance;
  final SafePlacesService _safePlaces = SafePlacesService.instance;
  final CloudTrackingService _cloud = CloudTrackingService.instance;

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

  // Inactivity Check during Live Walk
  int inactivityMinutes = 3;
  bool isInactivityPromptActive = false;
  int inactivityResponseRemaining = 0;
  LocationPoint? _lastMovedAnchor;
  DateTime? _lastMovementAt;

  // Cloud Live Tracking
  String firebaseDbUrl = '';
  bool cloudSynced = false;
  String? liveTrackingShareUrl;

  // Nearby Safe Places
  List<SafePlace> safePlaces = [];
  bool showSafePlaces = true;
  bool isLoadingSafePlaces = false;
  String? safePlacesStatusNote;

  // Fake Call Scheduling
  String fakeCallerName = PreferencesService.defaultFakeCallerName;
  String fakeCallerNumber = PreferencesService.defaultFakeCallerNumber;
  bool isFakeCallScheduled = false;
  int fakeCallDelayRemaining = 0;
  final StreamController<void> _fakeCallTriggerController =
      StreamController<void>.broadcast();
  Stream<void> get fakeCallTriggerStream => _fakeCallTriggerController.stream;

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
  Timer? _inactivityMonitorTimer;
  Timer? _inactivityResponseTimer;
  Timer? _fakeCallTimer;
  StreamSubscription<LocationPoint>? _locSub;
  StreamSubscription<SosTriggerSource>? _iotTriggerSub;
  StreamSubscription<IotConnectionState>? _iotStateSub;
  StreamSubscription<int>? _iotBatterySub;
  StreamSubscription<List<ScanResult>>? _scanSub;

  Future<void> init() async {
    await refreshContacts();
    await refreshSosHistory();
    await loadSettings();

    _locSub = _location.locationStream.listen(_onLocationUpdate);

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

    if (await _location.ensurePermission()) {
      currentLocation = await _location.getCurrentLocation(resolveAddress: false);
      notifyListeners();
      if (currentLocation != null && showSafePlaces) {
        unawaited(loadNearbySafePlaces());
      }
    }
  }

  void _onLocationUpdate(LocationPoint point) {
    currentLocation = point;
    if (isTracking) {
      routePoints.add(point);
      _updateMovementAnchor(point);
      unawaited(_syncCloudPoint(point));
    }
    notifyListeners();
  }

  void _updateMovementAnchor(LocationPoint point) {
    if (_lastMovedAnchor == null) {
      _lastMovedAnchor = point;
      _lastMovementAt = DateTime.now();
      return;
    }

    final movedMeters = Geolocator.distanceBetween(
      _lastMovedAnchor!.latitude,
      _lastMovedAnchor!.longitude,
      point.latitude,
      point.longitude,
    );

    if (movedMeters >= 15) {
      _lastMovedAnchor = point;
      _lastMovementAt = DateTime.now();
      if (isInactivityPromptActive) {
        acknowledgeInactivityPrompt();
      }
    }
  }

  Future<void> _syncCloudPoint(LocationPoint point, {bool isSos = false}) async {
    if (firebaseDbUrl.isEmpty) {
      cloudSynced = false;
      return;
    }
    final ok = await _cloud.pushUpdate(
      point: point,
      recentTrail: routePoints,
      isTracking: isTracking,
      isSos: isSos,
    );
    cloudSynced = ok;
    liveTrackingShareUrl = await _cloud.getShareableTrackingUrl();
    notifyListeners();
  }

  Future<void> loadSettings() async {
    userName = await _prefs.getUserName();
    sosMessage = await _prefs.getSosMessage();
    sosCountdownSetting = await _prefs.getSosCountdownSeconds();
    emergencyHelpline = await _prefs.getEmergencyHelpline();
    iotAutoSos = await _prefs.getIotAutoSos();
    fakeCallerName = await _prefs.getFakeCallerName();
    fakeCallerNumber = await _prefs.getFakeCallerNumber();
    firebaseDbUrl = await _prefs.getFirebaseDbUrl();
    inactivityMinutes = await _prefs.getInactivityMinutes();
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
      _stopInactivityMonitor();
      cloudSynced = false;
      unawaited(_cloud.markSessionEnded());
    } else {
      routePoints.clear();
      _cloud.startNewSession();
      final initial = await _location.getCurrentLocation(resolveAddress: false);
      if (initial != null) {
        currentLocation = initial;
        routePoints.add(initial);
        _lastMovedAnchor = initial;
        _lastMovementAt = DateTime.now();
      } else {
        _lastMovedAnchor = null;
        _lastMovementAt = DateTime.now();
      }
      await _location.startLiveTracking();
      isTracking = true;
      _startInactivityMonitor();
      if (initial != null) {
        unawaited(_syncCloudPoint(initial));
      }
    }
    notifyListeners();
  }

  void _startInactivityMonitor() {
    _inactivityMonitorTimer?.cancel();
    if (inactivityMinutes <= 0) return;

    _inactivityMonitorTimer =
        Timer.periodic(const Duration(seconds: 15), (_) {
      if (!isTracking || inactivityMinutes <= 0 || isInactivityPromptActive) {
        return;
      }
      final lastMove = _lastMovementAt;
      if (lastMove == null) return;

      final elapsed = DateTime.now().difference(lastMove);
      if (elapsed >= Duration(minutes: inactivityMinutes)) {
        _triggerInactivityPrompt();
      }
    });
  }

  void _triggerInactivityPrompt() {
    isInactivityPromptActive = true;
    inactivityResponseRemaining = 30;
    notifyListeners();

    unawaited(NotificationService.instance.showWalkReminder(
      title: 'Are you okay?',
      body: 'No movement detected during your walk. Tap "I\'m Okay" within 30s.',
    ));

    _inactivityResponseTimer?.cancel();
    _inactivityResponseTimer =
        Timer.periodic(const Duration(seconds: 1), (timer) {
      if (inactivityResponseRemaining <= 1) {
        timer.cancel();
        isInactivityPromptActive = false;
        inactivityResponseRemaining = 0;
        notifyListeners();
        triggerSosWithCountdown(SosTriggerSource.inactivityAlert);
      } else {
        inactivityResponseRemaining--;
        notifyListeners();
      }
    });
  }

  void acknowledgeInactivityPrompt() {
    _inactivityResponseTimer?.cancel();
    isInactivityPromptActive = false;
    inactivityResponseRemaining = 0;
    _lastMovementAt = DateTime.now();
    _lastMovedAnchor = currentLocation;
    notifyListeners();
  }

  void _stopInactivityMonitor() {
    _inactivityMonitorTimer?.cancel();
    _inactivityResponseTimer?.cancel();
    isInactivityPromptActive = false;
    inactivityResponseRemaining = 0;
  }

  Future<void> refreshCurrentLocation() async {
    currentLocation = await _location.getCurrentLocation();
    notifyListeners();
  }

  Future<void> loadNearbySafePlaces() async {
    final loc = currentLocation ??
        await _location.getCurrentLocation(resolveAddress: false);
    if (loc == null) {
      safePlacesStatusNote = 'Enable GPS to search nearby Police & Hospitals';
      notifyListeners();
      return;
    }

    currentLocation = loc;
    isLoadingSafePlaces = true;
    safePlacesStatusNote = null;
    notifyListeners();

    final result = await _safePlaces.fetchNearbySafePlaces(
      latitude: loc.latitude,
      longitude: loc.longitude,
    );

    safePlaces = result.places;
    isLoadingSafePlaces = false;
    safePlacesStatusNote = result.error ??
        '${result.places.length} nearby safe place(s) loaded';
    notifyListeners();
  }

  void toggleSafePlaces() {
    showSafePlaces = !showSafePlaces;
    if (showSafePlaces && safePlaces.isEmpty) {
      unawaited(loadNearbySafePlaces());
    }
    notifyListeners();
  }

  void scheduleFakeCall(int delaySeconds) {
    _fakeCallTimer?.cancel();
    if (delaySeconds <= 0) {
      isFakeCallScheduled = false;
      fakeCallDelayRemaining = 0;
      notifyListeners();
      _fakeCallTriggerController.add(null);
      return;
    }

    isFakeCallScheduled = true;
    fakeCallDelayRemaining = delaySeconds;
    notifyListeners();

    _fakeCallTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (fakeCallDelayRemaining <= 1) {
        timer.cancel();
        isFakeCallScheduled = false;
        fakeCallDelayRemaining = 0;
        notifyListeners();
        _fakeCallTriggerController.add(null);
      } else {
        fakeCallDelayRemaining--;
        notifyListeners();
      }
    });
  }

  void cancelScheduledFakeCall() {
    _fakeCallTimer?.cancel();
    isFakeCallScheduled = false;
    fakeCallDelayRemaining = 0;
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
    _inactivityMonitorTimer?.cancel();
    _inactivityResponseTimer?.cancel();
    _fakeCallTimer?.cancel();
    _fakeCallTriggerController.close();
    _locSub?.cancel();
    _iotTriggerSub?.cancel();
    _iotStateSub?.cancel();
    _iotBatterySub?.cancel();
    _scanSub?.cancel();
    super.dispose();
  }
}
