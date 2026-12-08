import 'package:shared_preferences/shared_preferences.dart';

class PreferencesService {
  PreferencesService._();
  static final PreferencesService instance = PreferencesService._();

  static const _kUserName = 'user_name';
  static const _kSosMessage = 'sos_message';
  static const _kSosCountdownSec = 'sos_countdown_sec';
  static const _kSosRepeatSec = 'sos_repeat_sec';
  static const _kEmergencyHelpline = 'emergency_helpline';
  static const _kIotAutoSos = 'iot_auto_sos';
  static const _kLastIotDeviceId = 'last_iot_device_id';
  static const _kFakeCallerName = 'fake_caller_name';
  static const _kFakeCallerNumber = 'fake_caller_number';
  static const _kFirebaseDbUrl = 'firebase_db_url';
  static const _kInactivityMinutes = 'inactivity_minutes';

  static const defaultSosMessage =
      'EMERGENCY SOS! I feel unsafe and need immediate help. My live location:';
  static const defaultHelpline = '112';
  static const defaultFakeCallerName = 'Mom';
  static const defaultFakeCallerNumber = '+91 98765 43210';

  SharedPreferences? _prefs;

  Future<SharedPreferences> get _store async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  Future<String> getUserName() async =>
      (await _store).getString(_kUserName) ?? 'HerSafeWalk User';

  Future<void> setUserName(String value) async =>
      (await _store).setString(_kUserName, value.trim());

  Future<String> getSosMessage() async =>
      (await _store).getString(_kSosMessage) ?? defaultSosMessage;

  Future<void> setSosMessage(String value) async =>
      (await _store).setString(_kSosMessage, value.trim());

  Future<int> getSosCountdownSeconds() async =>
      (await _store).getInt(_kSosCountdownSec) ?? 5;

  Future<void> setSosCountdownSeconds(int seconds) async =>
      (await _store).setInt(_kSosCountdownSec, seconds.clamp(0, 30));

  Future<int> getSosRepeatIntervalSeconds() async =>
      (await _store).getInt(_kSosRepeatSec) ?? 30;

  Future<void> setSosRepeatIntervalSeconds(int seconds) async =>
      (await _store).setInt(_kSosRepeatSec, seconds.clamp(10, 300));

  Future<String> getEmergencyHelpline() async =>
      (await _store).getString(_kEmergencyHelpline) ?? defaultHelpline;

  Future<void> setEmergencyHelpline(String number) async =>
      (await _store).setString(_kEmergencyHelpline, number.trim());

  Future<bool> getIotAutoSos() async =>
      (await _store).getBool(_kIotAutoSos) ?? true;

  Future<void> setIotAutoSos(bool enabled) async =>
      (await _store).setBool(_kIotAutoSos, enabled);

  Future<String?> getLastIotDeviceId() async =>
      (await _store).getString(_kLastIotDeviceId);

  Future<void> setLastIotDeviceId(String? deviceId) async {
    final store = await _store;
    if (deviceId == null) {
      await store.remove(_kLastIotDeviceId);
    } else {
      await store.setString(_kLastIotDeviceId, deviceId);
    }
  }

  Future<String> getFakeCallerName() async =>
      (await _store).getString(_kFakeCallerName) ?? defaultFakeCallerName;

  Future<void> setFakeCallerName(String value) async => (await _store)
      .setString(_kFakeCallerName, value.trim().isEmpty ? defaultFakeCallerName : value.trim());

  Future<String> getFakeCallerNumber() async =>
      (await _store).getString(_kFakeCallerNumber) ?? defaultFakeCallerNumber;

  Future<void> setFakeCallerNumber(String value) async => (await _store)
      .setString(_kFakeCallerNumber, value.trim().isEmpty ? defaultFakeCallerNumber : value.trim());

  Future<String> getFirebaseDbUrl() async =>
      (await _store).getString(_kFirebaseDbUrl) ?? '';

  Future<void> setFirebaseDbUrl(String value) async {
    var clean = value.trim();
    while (clean.endsWith('/')) {
      clean = clean.substring(0, clean.length - 1);
    }
    await (await _store).setString(_kFirebaseDbUrl, clean);
  }

  Future<int> getInactivityMinutes() async =>
      (await _store).getInt(_kInactivityMinutes) ?? 3;

  Future<void> setInactivityMinutes(int minutes) async =>
      (await _store).setInt(_kInactivityMinutes, minutes.clamp(0, 30));
}
