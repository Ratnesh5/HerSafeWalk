import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/safety_provider.dart';
import '../services/database_service.dart';
import '../services/preferences_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _nameCtrl = TextEditingController();
  final _msgCtrl = TextEditingController();
  final _helplineCtrl = TextEditingController();
  int _countdown = 5;

  @override
  void initState() {
    super.initState();
    final provider = context.read<SafetyProvider>();
    _nameCtrl.text = provider.userName;
    _msgCtrl.text = provider.sosMessage;
    _helplineCtrl.text = provider.emergencyHelpline;
    _countdown = provider.sosCountdownSetting;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _msgCtrl.dispose();
    _helplineCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveSettings() async {
    final prefs = PreferencesService.instance;
    await prefs.setUserName(_nameCtrl.text);
    await prefs.setSosMessage(_msgCtrl.text);
    await prefs.setEmergencyHelpline(_helplineCtrl.text);
    await prefs.setSosCountdownSeconds(_countdown);
    if (mounted) {
      await context.read<SafetyProvider>().loadSettings();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Settings saved')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SafetyProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Settings & SOS History')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'SOS Profile & Preferences',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Your Name (included in SOS SMS)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _msgCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Custom SOS Message Prefix',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _helplineCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Fallback Emergency Helpline',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('SOS Countdown Delay (seconds)'),
                      DropdownButton<int>(
                        value: _countdown,
                        items: const [0, 3, 5, 10, 15]
                            .map((s) => DropdownMenuItem(
                                  value: s,
                                  child: Text(s == 0 ? 'Instant' : '${s}s'),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _countdown = v);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _saveSettings,
                      child: const Text('Save Preferences'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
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
                        'SOS Event History',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      if (provider.sosHistory.isNotEmpty)
                        TextButton(
                          onPressed: () async {
                            await DatabaseService.instance.clearSosHistory();
                            await provider.refreshSosHistory();
                          },
                          child: const Text('Clear'),
                        ),
                    ],
                  ),
                  if (provider.sosHistory.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'No SOS events logged yet.',
                        style: TextStyle(color: Colors.black54),
                      ),
                    )
                  else
                    ...provider.sosHistory.map((e) {
                      final ts = DateFormat('MMM d, yyyy • h:mm a')
                          .format(e.timestamp);
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(e.triggerSource.label),
                        subtitle: Text('${e.address}\n$ts'),
                        isThreeLine: true,
                        trailing: Text('${e.contactsNotified} sent'),
                      );
                    }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
