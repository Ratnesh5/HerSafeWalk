import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/sos_event.dart';
import '../providers/safety_provider.dart';
import '../services/iot_ble_service.dart';
import '../services/permission_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  PermissionStatusSummary? _permSummary;

  @override
  void initState() {
    super.initState();
    _checkPerms();
  }

  Future<void> _checkPerms() async {
    final summary = await PermissionService.instance.checkSummary();
    if (mounted) {
      setState(() => _permSummary = summary);
    }
  }

  Future<void> _requestAllPermissions() async {
    final summary = await PermissionService.instance.requestAllCorePermissions();
    if (mounted) {
      setState(() => _permSummary = summary);
      context.read<SafetyProvider>().refreshCurrentLocation();
    }
  }

  void _showFakeCallSheet(BuildContext context, SafetyProvider provider) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Fake Incoming Call (${provider.fakeCallerName})',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            const Text(
              'Trigger a realistic ringing call screen immediately or after a short delay.',
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    provider.scheduleFakeCall(0);
                  },
                  icon: const Icon(Icons.ring_volume),
                  label: const Text('Ring Now'),
                ),
                ...[5, 15, 30].map((secs) {
                  return FilledButton.tonal(
                    onPressed: () {
                      Navigator.pop(ctx);
                      provider.scheduleFakeCall(secs);
                    },
                    child: Text('In ${secs}s'),
                  );
                }),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showSafeWalkTimerSheet(BuildContext context, SafetyProvider provider) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Start Safe Walk Check-In Timer',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            const Text(
              'If you do not tap "I\'m Safe" before the timer ends, SOS alerts will be sent automatically.',
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [5, 10, 15, 30].map((mins) {
                return FilledButton.tonal(
                  onPressed: () {
                    provider.startSafeWalkTimer(Duration(minutes: mins));
                    Navigator.pop(ctx);
                  },
                  child: Text('$mins min'),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SafetyProvider>();
    final iotConnected =
        provider.iotState == IotConnectionState.connected ||
            provider.iotState == IotConnectionState.simulated;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_permSummary != null && !_permSummary!.allCoreGranted)
          Card(
            color: const Color(0xFFFFF3CD),
            child: ListTile(
              leading: const Icon(Icons.warning_amber_rounded,
                  color: Color(0xFF856404)),
              title: const Text(
                'Permissions Needed',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Grant Location & SMS permissions for reliable SOS alerts.',
              ),
              trailing: FilledButton(
                onPressed: _requestAllPermissions,
                child: const Text('Grant'),
              ),
            ),
          ),

        if (provider.isSosCountdownActive) ...[
          const SizedBox(height: 8),
          Card(
            color: const Color(0xFFD92D58),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(
                    'Sending SOS in ${provider.sosCountdownRemaining}s',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    provider.pendingSosSource?.label ?? 'SOS Triggered',
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white),
                        ),
                        onPressed: provider.cancelSosCountdown,
                        child: const Text('CANCEL'),
                      ),
                      const SizedBox(width: 12),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFFD92D58),
                        ),
                        onPressed: () {
                          final src = provider.pendingSosSource ??
                              SosTriggerSource.appButton;
                          provider.cancelSosCountdown();
                          provider.triggerSosNow(src);
                        },
                        child: const Text('SEND NOW'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],

        if (provider.isWalkTimerActive) ...[
          const SizedBox(height: 8),
          Card(
            color: const Color(0xFFE6F6F3),
            child: ListTile(
              leading: const Icon(Icons.timer_outlined, color: Color(0xFF0F9D8A)),
              title: Text(
                'Safe Walk Timer: ${_formatDuration(provider.walkTimerRemaining)}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: const Text('Live location tracking is active'),
              trailing: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0F9D8A),
                ),
                onPressed: provider.cancelSafeWalkTimer,
                child: const Text("I'm Safe"),
              ),
            ),
          ),
        ],

        if (provider.isInactivityPromptActive) ...[
          const SizedBox(height: 8),
          Card(
            color: const Color(0xFFFFEBEE),
            child: ListTile(
              leading: const Icon(Icons.health_and_safety,
                  color: Color(0xFFD92D58)),
              title: Text(
                'Are you okay? (${provider.inactivityResponseRemaining}s)',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: const Text(
                'No movement detected during Live Walk. Confirm to cancel SOS.',
              ),
              trailing: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0F9D8A),
                ),
                onPressed: provider.acknowledgeInactivityPrompt,
                child: const Text("I'm Okay"),
              ),
            ),
          ),
        ],

        if (provider.isFakeCallScheduled) ...[
          const SizedBox(height: 8),
          Card(
            color: const Color(0xFFE8EEF9),
            child: ListTile(
              leading: const Icon(Icons.phone_callback, color: Color(0xFF1D4ED8)),
              title: Text(
                'Fake Call in ${provider.fakeCallDelayRemaining}s',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text('Caller: ${provider.fakeCallerName}'),
              trailing: TextButton(
                onPressed: provider.cancelScheduledFakeCall,
                child: const Text('Cancel'),
              ),
            ),
          ),
        ],

        const SizedBox(height: 16),

        // Main SOS Button
        Center(
          child: GestureDetector(
            onTap: () =>
                provider.triggerSosWithCountdown(SosTriggerSource.appButton),
            onLongPress: () =>
                provider.triggerSosNow(SosTriggerSource.appButton),
            child: Container(
              width: 196,
              height: 196,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const RadialGradient(
                  colors: [Color(0xFFFF4B72), Color(0xFFD92D58)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFD92D58).withValues(alpha: 0.35),
                    blurRadius: 28,
                    spreadRadius: 8,
                  ),
                ],
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.sos_rounded, size: 64, color: Colors.white),
                  SizedBox(height: 4),
                  Text(
                    'TAP FOR SOS',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Hold for instant alert',
                    style: TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(height: 24),

        // Status Overview
        Row(
          children: [
            Expanded(
              child: _StatusTile(
                icon: Icons.location_on_outlined,
                label: 'GPS',
                value: provider.currentLocation != null ? 'Ready' : 'No Fix',
                active: provider.currentLocation != null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatusTile(
                icon: Icons.watch_outlined,
                label: 'IoT Band',
                value: iotConnected
                    ? '${provider.iotBattery ?? 100}%'
                    : 'Offline',
                active: iotConnected,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatusTile(
                icon: Icons.people_outline,
                label: 'Contacts',
                value: '${provider.contacts.length} Saved',
                active: provider.contacts.isNotEmpty,
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // Quick Actions
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Quick Safety Actions',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: provider.callPrimaryOrHelpline,
                        icon: const Icon(Icons.call_outlined),
                        label: const Text('Call Help'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            _showSafeWalkTimerSheet(context, provider),
                        icon: const Icon(Icons.timer_outlined),
                        label: const Text('Walk Timer'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _showFakeCallSheet(context, provider),
                    icon: const Icon(Icons.ring_volume_outlined),
                    label: Text(
                      'Fake Incoming Call (${provider.fakeCallerName})',
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    onPressed: provider.toggleLiveTracking,
                    icon: Icon(
                      provider.isTracking
                          ? Icons.stop_circle_outlined
                          : Icons.my_location,
                    ),
                    label: Text(
                      provider.isTracking
                          ? 'Stop Live Location Tracking'
                          : 'Start Live Location Tracking',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 16),

        // Recent SOS Events
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Recent SOS Activity',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                if (provider.sosHistory.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'No SOS events recorded yet.',
                      style: TextStyle(color: Colors.black54),
                    ),
                  )
                else
                  ...provider.sosHistory.take(3).map((event) {
                    final timeStr =
                        DateFormat('MMM d, h:mm a').format(event.timestamp);
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor:
                            const Color(0xFFD92D58).withValues(alpha: 0.12),
                        child: const Icon(Icons.notifications_active_outlined,
                            color: Color(0xFFD92D58), size: 20),
                      ),
                      title: Text(event.triggerSource.label),
                      subtitle: Text(
                        '${event.contactsNotified} notified • $timeStr',
                      ),
                      trailing: Text(
                        event.status.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _formatDuration(Duration d) {
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }
}

class _StatusTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool active;

  const _StatusTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.active,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? const Color(0xFF0F9D8A) : Colors.grey;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 4),
            Text(label,
                style: const TextStyle(fontSize: 11, color: Colors.black54)),
            const SizedBox(height: 2),
            Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: active ? Colors.black87 : Colors.black45,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
