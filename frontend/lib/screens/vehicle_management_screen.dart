import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chalo/core/constants/app_colors.dart';
import 'package:chalo/core/network/api_client.dart';
import 'package:chalo/widgets/status_badge.dart';

class VehicleManagementScreen extends ConsumerStatefulWidget {
  const VehicleManagementScreen({super.key});

  @override
  ConsumerState<VehicleManagementScreen> createState() =>
      _VehicleManagementScreenState();
}

class _VehicleManagementScreenState
    extends ConsumerState<VehicleManagementScreen> {
  List<dynamic> _vehicles = [];
  Map<String, dynamic>? _driverVerif;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final vRes = await ApiClient().dio.get('/vehicles');
      dynamic dVerif;
      try {
        final dRes =
            await ApiClient().dio.get('/vehicles/driver-verification/status');
        dVerif = dRes.data;
      } catch (_) {}

      setState(() {
        _vehicles = vRes.data as List<dynamic>;
        _driverVerif = dVerif;
        _isLoading = false;
      });
    } catch (_) {
      setState(() => _isLoading = false);
    }
  }

  void _showAddVehicleDialog() {
    final makeController = TextEditingController(text: 'Maruti Suzuki');
    final modelController = TextEditingController(text: 'Swift Dzire');
    final plateController = TextEditingController();
    final yearController = TextEditingController(text: '2023');
    final colorController = TextEditingController(text: 'White');
    int seats = 4;

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Add Vehicle'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                    controller: makeController,
                    decoration:
                        const InputDecoration(labelText: 'Make / Brand')),
                const SizedBox(height: 10),
                TextField(
                    controller: modelController,
                    decoration: const InputDecoration(labelText: 'Model')),
                const SizedBox(height: 10),
                TextField(
                  controller: plateController,
                  decoration: const InputDecoration(
                      labelText: 'Registration Plate (e.g. PB08AB1234)'),
                  textCapitalization: TextCapitalization.characters,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                        child: TextField(
                            controller: yearController,
                            decoration:
                                const InputDecoration(labelText: 'Year'))),
                    const SizedBox(width: 10),
                    Expanded(
                        child: TextField(
                            controller: colorController,
                            decoration:
                                const InputDecoration(labelText: 'Color'))),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  initialValue: seats,
                  decoration:
                      const InputDecoration(labelText: 'Passenger Seats'),
                  items: [1, 2, 3, 4, 5, 6]
                      .map((s) => DropdownMenuItem(
                          value: s, child: Text('$s passenger seats')))
                      .toList(),
                  onChanged: (val) => setDlgState(() => seats = val ?? 4),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel')),
            ElevatedButton(
              style:
                  ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: () async {
                if (plateController.text.trim().isEmpty) return;
                try {
                  await ApiClient().dio.post('/vehicles', data: {
                    'make': makeController.text.trim(),
                    'model': modelController.text.trim(),
                    'year': int.tryParse(yearController.text.trim()) ?? 2023,
                    'color': colorController.text.trim(),
                    'license_plate': plateController.text.trim().toUpperCase(),
                    'vehicle_type': 'sedan',
                    'seating_capacity': seats + 1,
                    'available_passenger_seats': seats,
                  });
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  _loadData();
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text(
                            'Registration plate duplicate or invalid data')),
                  );
                }
              },
              child: const Text('Save Vehicle',
                  style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  void _showDriverVerifDialog() {
    final dlController = TextEditingController(text: 'DL-08-2022009876');
    showDialog(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: const Text('Driver License Verification'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
                'Submit your official Indian driving licence number for administrator verification.'),
            const SizedBox(height: 14),
            TextField(
                controller: dlController,
                decoration:
                    const InputDecoration(labelText: 'Driving Licence Number')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dlgCtx),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () async {
              try {
                await ApiClient()
                    .dio
                    .post('/vehicles/driver-verification', data: {
                  'license_number': dlController.text.trim(),
                });
                if (!dlgCtx.mounted) return;
                Navigator.pop(dlgCtx);
                _loadData();
              } catch (_) {}
            },
            child: const Text('Submit', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Vehicle & Driver Verification')),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Driver Verification Status Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Driving Licence Verification',
                                  style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold)),
                              StatusBadge(
                                  status: _driverVerif?['review_status'] ??
                                      'not_submitted'),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _driverVerif != null
                                ? 'Licence: ${_driverVerif!['license_number']}'
                                : 'No licence submitted yet. Submit to become an approved driver.',
                            style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondaryLight),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.badge_outlined, size: 16),
                            label: Text(_driverVerif == null
                                ? 'Submit Licence'
                                : 'Update Licence Details'),
                            onPressed: _showDriverVerifDialog,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Registered Vehicles Header & Add Button
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Registered Vehicles',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold)),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              minimumSize: const Size(110, 36)),
                          icon: const Icon(Icons.add,
                              size: 16, color: Colors.white),
                          label: const Text('Add Vehicle',
                              style:
                                  TextStyle(fontSize: 12, color: Colors.white)),
                          onPressed: _showAddVehicleDialog,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    if (_vehicles.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Center(child: Text('No vehicles added yet.')),
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _vehicles.length,
                        itemBuilder: (ctx, idx) {
                          final v = _vehicles[idx];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: ListTile(
                              leading: const CircleAvatar(
                                backgroundColor: AppColors.tagBg,
                                child: Icon(Icons.directions_car,
                                    color: AppColors.primary),
                              ),
                              title: Text(
                                  '${v['make']} ${v['model']} (${v['year']})',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                              subtitle: Text(
                                  'Plate: ${v['license_plate']} • ${v['available_passenger_seats']} seats'),
                              trailing: StatusBadge(
                                  status: v['is_verified'] == true
                                      ? 'approved'
                                      : 'pending'),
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
