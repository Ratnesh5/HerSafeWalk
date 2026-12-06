import 'dart:async';
import 'dart:convert';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../models/sos_event.dart';

/// BLE UUIDs matching the HerSafeWalk ESP32 wearable firmware.
class HerSafeWalkBleUuids {
  static final Guid serviceUuid =
      Guid('4fafc201-1fb5-459e-8fcc-c5c9c331914b');
  static final Guid sosCharUuid =
      Guid('beb5483e-36e1-4688-b7f5-ea07361b26a8');
  static final Guid batteryCharUuid =
      Guid('beb5483e-36e1-4688-b7f5-ea07361b26a9');
  static final Guid commandCharUuid =
      Guid('beb5483e-36e1-4688-b7f5-ea07361b26aa');
}

enum IotConnectionState {
  disconnected,
  scanning,
  connecting,
  connected,
  simulated,
}

class IotBleService {
  IotBleService._();
  static final IotBleService instance = IotBleService._();

  final StreamController<SosTriggerSource> _sosTriggerController =
      StreamController<SosTriggerSource>.broadcast();
  final StreamController<int> _batteryController =
      StreamController<int>.broadcast();
  final StreamController<IotConnectionState> _stateController =
      StreamController<IotConnectionState>.broadcast();
  final StreamController<List<ScanResult>> _scanResultsController =
      StreamController<List<ScanResult>>.broadcast();

  Stream<SosTriggerSource> get sosTriggerStream => _sosTriggerController.stream;
  Stream<int> get batteryStream => _batteryController.stream;
  Stream<IotConnectionState> get stateStream => _stateController.stream;
  Stream<List<ScanResult>> get scanResultsStream =>
      _scanResultsController.stream;

  BluetoothDevice? _connectedDevice;
  BluetoothCharacteristic? _commandChar;
  StreamSubscription<List<ScanResult>>? _scanSub;
  StreamSubscription<BluetoothConnectionState>? _connSub;
  StreamSubscription<List<int>>? _sosCharSub;
  StreamSubscription<List<int>>? _batteryCharSub;

  IotConnectionState _state = IotConnectionState.disconnected;
  IotConnectionState get state => _state;
  String? get connectedDeviceName => _state == IotConnectionState.simulated
      ? 'HerSafeWalk Band (Simulated)'
      : _connectedDevice?.platformName;

  void _setState(IotConnectionState next) {
    _state = next;
    _stateController.add(next);
  }

  Future<void> startScan({Duration timeout = const Duration(seconds: 8)}) async {
    _setState(IotConnectionState.scanning);
    await _scanSub?.cancel();

    _scanSub = FlutterBluePlus.scanResults.listen((results) {
      _scanResultsController.add(results);
    });

    await FlutterBluePlus.startScan(timeout: timeout);
    if (_state == IotConnectionState.scanning) {
      _setState(IotConnectionState.disconnected);
    }
  }

  Future<void> stopScan() async {
    await FlutterBluePlus.stopScan();
    await _scanSub?.cancel();
    if (_state == IotConnectionState.scanning) {
      _setState(IotConnectionState.disconnected);
    }
  }

  Future<void> connectToDevice(BluetoothDevice device) async {
    await stopScan();
    _setState(IotConnectionState.connecting);

    try {
      await device.connect(timeout: const Duration(seconds: 10));
      _connectedDevice = device;

      _connSub?.cancel();
      _connSub = device.connectionState.listen((connState) {
        if (connState == BluetoothConnectionState.disconnected &&
            _state != IotConnectionState.simulated) {
          _cleanupCharacteristics();
          _setState(IotConnectionState.disconnected);
        }
      });

      final services = await device.discoverServices();
      for (final service in services) {
        if (service.uuid == HerSafeWalkBleUuids.serviceUuid) {
          for (final char in service.characteristics) {
            if (char.uuid == HerSafeWalkBleUuids.sosCharUuid) {
              await char.setNotifyValue(true);
              _sosCharSub = char.onValueReceived.listen(_handleSosPayload);
            } else if (char.uuid == HerSafeWalkBleUuids.batteryCharUuid) {
              await char.setNotifyValue(true);
              _batteryCharSub = char.onValueReceived.listen((bytes) {
                if (bytes.isNotEmpty) {
                  _batteryController.add(bytes.first.clamp(0, 100));
                }
              });
              final initial = await char.read();
              if (initial.isNotEmpty) {
                _batteryController.add(initial.first.clamp(0, 100));
              }
            } else if (char.uuid == HerSafeWalkBleUuids.commandCharUuid) {
              _commandChar = char;
            }
          }
        }
      }

      _setState(IotConnectionState.connected);
    } catch (_) {
      _setState(IotConnectionState.disconnected);
      rethrow;
    }
  }

  void _handleSosPayload(List<int> bytes) {
    final payload = utf8.decode(bytes, allowMalformed: true).trim().toUpperCase();
    if (payload.contains('SOS_FALL')) {
      _sosTriggerController.add(SosTriggerSource.iotFall);
    } else if (payload.contains('SOS_SHAKE')) {
      _sosTriggerController.add(SosTriggerSource.iotShake);
    } else if (payload.contains('SOS')) {
      _sosTriggerController.add(SosTriggerSource.iotButton);
    }
  }

  Future<void> sendCommand(String command) async {
    if (_state == IotConnectionState.simulated) return;
    final char = _commandChar;
    if (char == null) return;
    await char.write(utf8.encode(command), withoutResponse: false);
  }

  void connectSimulatedDevice() {
    _setState(IotConnectionState.simulated);
    _batteryController.add(87);
  }

  void simulateTrigger(SosTriggerSource source) {
    if (_state != IotConnectionState.simulated) {
      connectSimulatedDevice();
    }
    _sosTriggerController.add(source);
  }

  Future<void> disconnect() async {
    _cleanupCharacteristics();
    if (_connectedDevice != null) {
      await _connectedDevice!.disconnect();
      _connectedDevice = null;
    }
    await _connSub?.cancel();
    _setState(IotConnectionState.disconnected);
  }

  void _cleanupCharacteristics() {
    _sosCharSub?.cancel();
    _batteryCharSub?.cancel();
    _commandChar = null;
  }

  void dispose() {
    _scanSub?.cancel();
    _connSub?.cancel();
    _cleanupCharacteristics();
    _sosTriggerController.close();
    _batteryController.close();
    _stateController.close();
    _scanResultsController.close();
  }
}
