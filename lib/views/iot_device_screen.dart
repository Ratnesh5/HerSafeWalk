import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/sos_event.dart';
import '../providers/safety_provider.dart';
import '../services/iot_ble_service.dart';
import '../services/preferences_service.dart';

class IotDeviceScreen extends StatelessWidget {
  const IotDeviceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SafetyProvider>();
    final state = provider.iotState;
    final isConnected = state == IotConnectionState.connected ||
        state == IotConnectionState.simulated;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Connection Status Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: isConnected
                          ? const Color(0xFF0F9D8A).withValues(alpha: 0.14)
                          : Colors.grey.shade200,
                      child: Icon(
                        Icons.bluetooth_connected,
                        color: isConnected
                            ? const Color(0xFF0F9D8A)
                            : Colors.black54,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            IotBleService.instance.connectedDeviceName ??
                                'No IoT Wearable Connected',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            _stateLabel(state, provider.iotBattery),
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isConnected)
                      OutlinedButton(
                        onPressed: provider.disconnectBle,
                        child: const Text('Disconnect'),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Auto-Trigger SOS on Wearable Signal'),
                  subtitle: const Text(
                    'Automatically start SOS countdown when the band sends a panic or fall event',
                  ),
                  value: provider.iotAutoSos,
                  onChanged: (val) async {
                    await PreferencesService.instance.setIotAutoSos(val);
                    await provider.loadSettings();
                  },
                ),
                if (isConnected) ...[
                  const Divider(),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: () => provider.sendIotBuzzer(true),
                          icon: const Icon(Icons.volume_up_outlined),
                          label: const Text('Buzz Band'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => provider.sendIotBuzzer(false),
                          icon: const Icon(Icons.volume_off_outlined),
                          label: const Text('Stop Buzz'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // BLE Scanner Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'ESP32 BLE Devices',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                    FilledButton.icon(
                      onPressed: state == IotConnectionState.scanning
                          ? provider.stopBleScan
                          : provider.startBleScan,
                      icon: Icon(
                        state == IotConnectionState.scanning
                            ? Icons.stop
                            : Icons.bluetooth_searching,
                      ),
                      label: Text(
                        state == IotConnectionState.scanning
                            ? 'Scanning...'
                            : 'Scan BLE',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (provider.scanResults.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Tap "Scan BLE" near your powered ESP32 HerSafeWalk wearable.',
                      style: TextStyle(color: Colors.black54),
                    ),
                  )
                else
                  ...provider.scanResults.map((r) {
                    final name = r.device.platformName.isNotEmpty
                        ? r.device.platformName
                        : 'Unnamed BLE Device';
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.watch),
                      title: Text(name),
                      subtitle:
                          Text('${r.device.remoteId.str} • RSSI ${r.rssi}'),
                      trailing: FilledButton.tonal(
                        onPressed: () => provider.connectBleDevice(r.device),
                        child: const Text('Connect'),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // Built-in IoT Simulator Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'IoT Hardware Simulator',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Test wearable-to-app SOS triggers without physical ESP32 hardware.',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: provider.connectSimulatedIot,
                      icon: const Icon(Icons.link),
                      label: const Text('Connect Sim Band'),
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFD92D58),
                      ),
                      onPressed: () => provider
                          .simulateIotTrigger(SosTriggerSource.iotButton),
                      icon: const Icon(Icons.touch_app),
                      label: const Text('Simulate Panic Button'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => provider
                          .simulateIotTrigger(SosTriggerSource.iotFall),
                      icon: const Icon(Icons.sensors_outlined),
                      label: const Text('Simulate Fall'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => provider
                          .simulateIotTrigger(SosTriggerSource.iotShake),
                      icon: const Icon(Icons.vibration),
                      label: const Text('Simulate Shake'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _stateLabel(IotConnectionState state, int? battery) {
    final batText = battery != null ? ' • Battery $battery%' : '';
    switch (state) {
      case IotConnectionState.disconnected:
        return 'Disconnected';
      case IotConnectionState.scanning:
        return 'Scanning for BLE wearables...';
      case IotConnectionState.connecting:
        return 'Connecting...';
      case IotConnectionState.connected:
        return 'Connected via BLE$batText';
      case IotConnectionState.simulated:
        return 'Simulated Mode Active$batText';
    }
  }
}
