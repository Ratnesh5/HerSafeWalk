import 'package:flutter/services.dart';

class RingtoneService {
  RingtoneService._();
  static final RingtoneService instance = RingtoneService._();

  static const MethodChannel _channel =
      MethodChannel('com.hersafewalk.app/ringtone');

  Future<void> startRingtone() async {
    try {
      await _channel.invokeMethod<bool>('startRingtone');
    } on PlatformException {
      // Ignore on unsupported devices
    } on MissingPluginException {
      // Ignore in widget tests / non-Android environments
    }
  }

  Future<void> stopRingtone() async {
    try {
      await _channel.invokeMethod<bool>('stopRingtone');
    } on PlatformException {
      // Ignore
    } on MissingPluginException {
      // Ignore
    }
  }
}
