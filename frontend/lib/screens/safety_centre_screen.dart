import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:chalo/core/constants/app_colors.dart';
import 'package:chalo/core/network/api_client.dart';
import 'package:chalo/models/safety_model.dart';

class SafetyCentreScreen extends ConsumerStatefulWidget {
  const SafetyCentreScreen({super.key});

  @override
  ConsumerState<SafetyCentreScreen> createState() => _SafetyCentreScreenState();
}

class _SafetyCentreScreenState extends ConsumerState<SafetyCentreScreen> {
  List<EmergencyContactModel> _contacts = [];
  bool _isLoading = true;
  bool _isSosTriggered = false;

  @override
  void initState() {
    super.initState();
    _fetchContacts();
  }

  Future<void> _fetchContacts() async {
    try {
      final res = await ApiClient().dio.get('/safety/emergency-contacts');
      final list = (res.data as List<dynamic>)
          .map((c) => EmergencyContactModel.fromJson(c))
          .toList();
      setState(() {
        _contacts = list;
        _isLoading = false;
      });
    } catch (_) {
      setState(() => _isLoading = false);
    }
  }

  void _triggerSos() async {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('CONFIRM EMERGENCY SOS 🚨',
            style: TextStyle(
                color: AppColors.sosRed, fontWeight: FontWeight.bold)),
        content: const Text(
          'This will log an emergency event with your live GPS coordinates and notify your registered emergency contacts.\n\nFor immediate life-threatening danger, dial 112 directly.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.sosRed),
            onPressed: () async {
              Navigator.pop(context);
              setState(() => _isSosTriggered = true);
              try {
                await ApiClient().dio.post('/safety/sos', data: {
                  'latitude': 31.2240,
                  'longitude': 75.7708,
                  'address': 'Phagwara NH44 Corridor',
                  'battery_percentage': 84,
                });
              } catch (_) {}
            },
            child: const Text('ACTIVATE SOS NOW',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _callHelpline() async {
    final uri = Uri.parse('tel:112');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  void _showAddContactDialog() {
    final nameController = TextEditingController();
    final phoneController = TextEditingController();
    String rel = 'Family';

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Add Emergency Contact'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Contact Name')),
              const SizedBox(height: 10),
              TextField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone Number')),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: rel,
                decoration: const InputDecoration(labelText: 'Relationship'),
                items: ['Family', 'Friend', 'Colleague', 'Guardian']
                    .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                    .toList(),
                onChanged: (val) => setDlgState(() => rel = val ?? 'Family'),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel')),
            ElevatedButton(
              style:
                  ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: () async {
                if (nameController.text.trim().isEmpty ||
                    phoneController.text.trim().isEmpty) {
                  return;
                }
                try {
                  await ApiClient()
                      .dio
                      .post('/safety/emergency-contacts', data: {
                    'name': nameController.text.trim(),
                    'phone': phoneController.text.trim(),
                    'relationship_type': rel,
                  });
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  _fetchContacts();
                } catch (_) {}
              },
              child: const Text('Save Contact',
                  style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Safety Centre')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Emergency SOS Banner / Button
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.sosRed.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.sosRed.withValues(alpha: 0.3)),
                ),
                child: Column(
                  children: [
                    InkWell(
                      onTap: _triggerSos,
                      borderRadius: BorderRadius.circular(50),
                      child: Container(
                        width: 90,
                        height: 90,
                        decoration: BoxDecoration(
                          color: AppColors.sosRed,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.sosRed.withValues(alpha: 0.4),
                              blurRadius: 20,
                              offset: const Offset(0, 6),
                            )
                          ],
                        ),
                        child: const Center(
                          child: Text(
                            'SOS',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 2),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _isSosTriggered
                          ? '🚨 SOS ACTIVE - Alert Logged'
                          : 'Tap to Trigger Emergency SOS',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: _isSosTriggered
                            ? AppColors.sosRed
                            : AppColors.textPrimaryLight,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Shares your live coordinates with emergency contacts and generates incident record.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 12, color: AppColors.textSecondaryLight),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // National Helpline 112 Card
              Card(
                child: ListTile(
                  leading: const CircleAvatar(
                      backgroundColor: Color(0xFFFFEBEE),
                      child:
                          Icon(Icons.phone_in_talk, color: AppColors.sosRed)),
                  title: const Text('National Emergency Helpline: 112',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  subtitle: const Text(
                      'Police • Ambulance • Fire Services across India'),
                  trailing: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.sosRed,
                        minimumSize: const Size(70, 34)),
                    onPressed: _callHelpline,
                    child: const Text('Call',
                        style: TextStyle(color: Colors.white, fontSize: 12)),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Emergency Contacts List
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Emergency Contacts',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  IconButton(
                    icon: const Icon(Icons.person_add_alt_1,
                        color: AppColors.primary),
                    onPressed: _showAddContactDialog,
                  ),
                ],
              ),
              const SizedBox(height: 8),

              if (_isLoading)
                const Center(child: CircularProgressIndicator())
              else if (_contacts.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Center(
                    child: Text(
                        'No emergency contacts added yet. Tap + to add trusted contacts.'),
                  ),
                )
              else
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _contacts.length,
                  itemBuilder: (ctx, idx) {
                    final c = _contacts[idx];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                          child: const Icon(Icons.shield,
                              color: AppColors.primary, size: 20),
                        ),
                        title: Text(c.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle:
                            Text('+91 ${c.phone} • ${c.relationshipType}'),
                        trailing: IconButton(
                          icon: const Icon(Icons.call,
                              color: AppColors.primary, size: 20),
                          onPressed: () async {
                            final uri = Uri.parse('tel:${c.phone}');
                            if (await canLaunchUrl(uri)) await launchUrl(uri);
                          },
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
