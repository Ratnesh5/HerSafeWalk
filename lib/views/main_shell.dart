import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/safety_provider.dart';
import 'contacts_screen.dart';
import 'fake_call_screen.dart';
import 'home_screen.dart';
import 'iot_device_screen.dart';
import 'live_map_screen.dart';
import 'settings_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;
  final Set<int> _visitedTabs = {0};
  StreamSubscription<void>? _fakeCallSub;

  @override
  void initState() {
    super.initState();
    final provider = context.read<SafetyProvider>();
    _fakeCallSub = provider.fakeCallTriggerStream.listen((_) {
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => FakeCallScreen(
            callerName: provider.fakeCallerName,
            callerNumber: provider.fakeCallerNumber,
          ),
        ),
      );
    });
  }

  @override
  void dispose() {
    _fakeCallSub?.cancel();
    super.dispose();
  }

  Widget _buildTab(int index) {
    if (!_visitedTabs.contains(index)) {
      return const SizedBox.shrink();
    }
    switch (index) {
      case 0:
        return const HomeScreen();
      case 1:
        return const LiveMapScreen();
      case 2:
        return const ContactsScreen();
      case 3:
        return const IotDeviceScreen();
      default:
        return const HomeScreen();
    }
  }

  static const _titles = [
    'HerSafeWalk',
    'Live Location',
    'Trusted Contacts',
    'IoT Wearable',
  ];

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SafetyProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.shield_rounded, color: Color(0xFFD92D58)),
            const SizedBox(width: 8),
            Text(
              _titles[_selectedIndex],
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        actions: [
          if (provider.isTracking)
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF0F9D8A).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Row(
                children: [
                  Icon(Icons.sensors, size: 16, color: Color(0xFF0F9D8A)),
                  SizedBox(width: 4),
                  Text(
                    'LIVE',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F9D8A),
                    ),
                  ),
                ],
              ),
            ),
          IconButton(
            tooltip: 'Settings & SOS History',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: List.generate(4, _buildTab),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) => setState(() {
          _selectedIndex = index;
          _visitedTabs.add(index);
        }),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map_rounded),
            label: 'Live Map',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people_rounded),
            label: 'Contacts',
          ),
          NavigationDestination(
            icon: Icon(Icons.watch_outlined),
            selectedIcon: Icon(Icons.watch_rounded),
            label: 'IoT Band',
          ),
        ],
      ),
    );
  }
}
