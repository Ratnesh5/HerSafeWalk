import 'package:material_ui/material_ui.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:provider/provider.dart';

import '../models/trusted_contact.dart';
import '../providers/safety_provider.dart';
import '../services/sos_service.dart';

class ContactsScreen extends StatelessWidget {
  const ContactsScreen({super.key});

  Future<void> _showAddEditDialog(
    BuildContext context, {
    TrustedContact? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final relationCtrl =
        TextEditingController(text: existing?.relationship ?? 'Family');
    var isPrimary = existing?.isPrimary ?? false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? 'Add Trusted Contact' : 'Edit Contact'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Full Name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone Number'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: relationCtrl,
                  decoration: const InputDecoration(labelText: 'Relationship'),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Primary Emergency Contact'),
                  value: isPrimary,
                  onChanged: (val) => setState(() => isPrimary = val),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                final phone = phoneCtrl.text.trim();
                if (name.isEmpty || phone.isEmpty) return;

                final contact = TrustedContact(
                  id: existing?.id,
                  name: name,
                  phone: phone,
                  relationship: relationCtrl.text.trim().isEmpty
                      ? 'Family'
                      : relationCtrl.text.trim(),
                  isPrimary: isPrimary,
                  createdAt: existing?.createdAt ?? DateTime.now(),
                );

                await context.read<SafetyProvider>().addOrUpdateContact(contact);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickFromPhoneBook(BuildContext context) async {
    final granted = await FlutterContacts.requestPermission(readonly: true);
    if (!granted) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Contacts permission denied')),
        );
      }
      return;
    }

    final picked = await FlutterContacts.openExternalPick();
    if (picked == null || picked.phones.isEmpty) return;

    final contact = TrustedContact(
      name: picked.displayName,
      phone: picked.phones.first.number,
      relationship: 'Trusted',
      createdAt: DateTime.now(),
    );

    if (context.mounted) {
      await context.read<SafetyProvider>().addOrUpdateContact(contact);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SafetyProvider>();

    return Scaffold(
      body: provider.contacts.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.group_add_outlined,
                        size: 56, color: Colors.grey.shade400),
                    const SizedBox(height: 12),
                    const Text(
                      'No Trusted Contacts Yet',
                      style:
                          TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Add family or friends who should receive your live location during an SOS alert.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: provider.contacts.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (ctx, i) {
                final c = provider.contacts[i];
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: c.isPrimary
                          ? const Color(0xFFD92D58).withValues(alpha: 0.14)
                          : Colors.grey.shade200,
                      child: Icon(
                        c.isPrimary ? Icons.star_rounded : Icons.person,
                        color: c.isPrimary
                            ? const Color(0xFFD92D58)
                            : Colors.black54,
                      ),
                    ),
                    title: Text(
                      c.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text('${c.phone} • ${c.relationship}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Call',
                          icon: const Icon(Icons.call_outlined),
                          onPressed: () => SosService.instance
                              .callEmergencyNumber(overridePhone: c.phone),
                        ),
                        IconButton(
                          tooltip: 'Edit',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () =>
                              _showAddEditDialog(context, existing: c),
                        ),
                        IconButton(
                          tooltip: 'Delete',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => provider.deleteContact(c.id!),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          FloatingActionButton.small(
            heroTag: 'pick_phonebook',
            tooltip: 'Import from Phonebook',
            onPressed: () => _pickFromPhoneBook(context),
            child: const Icon(Icons.contacts_outlined),
          ),
          const SizedBox(height: 10),
          FloatingActionButton.extended(
            heroTag: 'add_manual',
            onPressed: () => _showAddEditDialog(context),
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Add Contact'),
          ),
        ],
      ),
    );
  }
}
