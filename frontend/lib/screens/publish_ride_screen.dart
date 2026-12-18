import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:chalo/core/constants/app_colors.dart';
import 'package:chalo/core/network/api_client.dart';
import 'package:chalo/providers/rides_provider.dart';
import 'package:chalo/widgets/app_button.dart';
import 'package:chalo/screens/vehicle_management_screen.dart';

class PublishRideScreen extends ConsumerStatefulWidget {
  const PublishRideScreen({super.key});

  @override
  ConsumerState<PublishRideScreen> createState() => _PublishRideScreenState();
}

class _PublishRideScreenState extends ConsumerState<PublishRideScreen> {
  final _pickupController = TextEditingController(text: 'Jalandhar City Bus Stand');
  final _destController = TextEditingController(text: 'Chandigarh Sector 17');
  final _stopController = TextEditingController(text: 'Phagwara LPU Main Gate');
  final _fareController = TextEditingController(text: '220');

  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _selectedTime = const TimeOfDay(hour: 8, minute: 30);

  int _seats = 3;
  bool _hasAc = true;
  bool _allowMusic = true;
  bool _allowSmoking = false;
  bool _allowPets = false;
  bool _womenOnly = false;
  String _bookingMode = 'manual_approval'; // or 'instant'

  int? _selectedVehicleId;
  List<dynamic> _vehicles = [];
  bool _isLoadingVehicles = true;

  @override
  void initState() {
    super.initState();
    _fetchVehicles();
  }

  Future<void> _fetchVehicles() async {
    try {
      final res = await ApiClient().dio.get('/vehicles');
      final list = res.data as List<dynamic>;
      setState(() {
        _vehicles = list;
        if (list.isNotEmpty) {
          _selectedVehicleId = list.first['id'];
        }
        _isLoadingVehicles = false;
      });
    } catch (_) {
      setState(() => _isLoadingVehicles = false);
    }
  }

  Future<void> _handlePublish() async {
    if (_selectedVehicleId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add a verified vehicle first')),
      );
      return;
    }

    final fareRupees = int.tryParse(_fareController.text.trim()) ?? 200;
    final farePaise = fareRupees * 100;

    final depDateTime = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    final rideData = {
      'vehicle_id': _selectedVehicleId,
      'pickup_title': _pickupController.text.trim(),
      'pickup_latitude': 31.3260,
      'pickup_longitude': 75.5762,
      'destination_title': _destController.text.trim(),
      'destination_latitude': 30.7398,
      'destination_longitude': 76.7827,
      'departure_time': depDateTime.toIso8601String(),
      'total_seats': _seats,
      'available_seats': _seats,
      'price_per_seat_paise': farePaise,
      'booking_mode': _bookingMode,
      'allow_smoking': _allowSmoking,
      'allow_music': _allowMusic,
      'allow_pets': _allowPets,
      'has_ac': _hasAc,
      'luggage_size': 'medium',
      'women_only': _womenOnly,
      'stops': _stopController.text.trim().isNotEmpty
          ? [
              {
                'stop_order': 1,
                'stop_title': _stopController.text.trim(),
                'latitude': 31.2240,
                'longitude': 75.7708,
                'price_from_pickup_paise': (farePaise * 0.3).round(),
              }
            ]
          : [],
    };

    final ok = await ref.read(ridesProvider.notifier).publishRide(rideData);
    if (ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ride published successfully! Co-riders can now find your journey.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ridesState = ref.watch(ridesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Publish a Ride')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Vehicle selection or add vehicle reminder
              if (_isLoadingVehicles)
                const LinearProgressIndicator()
              else if (_vehicles.isEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded, color: AppColors.warning),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text('You need to add a vehicle before publishing a ride.', style: TextStyle(fontSize: 13)),
                      ),
                      TextButton(
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const VehicleManagementScreen())),
                        child: const Text('Add Vehicle', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                )
              else
                DropdownButtonFormField<int>(
                  initialValue: _selectedVehicleId,
                  decoration: const InputDecoration(labelText: 'Select Vehicle', prefixIcon: Icon(Icons.directions_car)),
                  items: _vehicles.map<DropdownMenuItem<int>>((v) {
                    return DropdownMenuItem<int>(
                      value: v['id'],
                      child: Text('${v['make']} ${v['model']} (${v['license_plate']})'),
                    );
                  }).toList(),
                  onChanged: (val) => setState(() => _selectedVehicleId = val),
                ),
              const SizedBox(height: 16),

              // Route Details
              TextField(
                controller: _pickupController,
                decoration: const InputDecoration(labelText: 'Pickup Point', prefixIcon: Icon(Icons.circle, size: 14, color: AppColors.primary)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _stopController,
                decoration: const InputDecoration(labelText: 'Intermediate Stop (Optional)', prefixIcon: Icon(Icons.add_location_alt_outlined)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _destController,
                decoration: const InputDecoration(labelText: 'Destination Point', prefixIcon: Icon(Icons.location_on, size: 16, color: AppColors.error)),
              ),
              const SizedBox(height: 16),

              // Schedule: Date & Time Picker
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.calendar_today, size: 16),
                      label: Text(DateFormat('d MMM yyyy').format(_selectedDate)),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _selectedDate,
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 60)),
                        );
                        if (picked != null) setState(() => _selectedDate = picked);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.access_time, size: 16),
                      label: Text(_selectedTime.format(context)),
                      onPressed: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: _selectedTime,
                        );
                        if (picked != null) setState(() => _selectedTime = picked);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Seats & Contribution Fare
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _seats,
                      decoration: const InputDecoration(labelText: 'Available Seats'),
                      items: [1, 2, 3, 4, 5, 6].map((s) => DropdownMenuItem(value: s, child: Text('$s seat(s)'))).toList(),
                      onChanged: (val) => setState(() => _seats = val ?? 3),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _fareController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Fare / Seat (₹)', prefixText: '₹ '),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Booking Mode
              const Text('Booking Confirmation Mode', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Row(
                children: [
                  ChoiceChip(
                    label: const Text('Manual Approval'),
                    selected: _bookingMode == 'manual_approval',
                    onSelected: (_) => setState(() => _bookingMode = 'manual_approval'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Instant Booking ⚡'),
                    selected: _bookingMode == 'instant',
                    onSelected: (_) => setState(() => _bookingMode = 'instant'),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Preferences Toggles
              const Text('Preferences & Amenities', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Women-Only Ride 👩'),
                subtitle: const Text('Only verified female passengers can book'),
                value: _womenOnly,
                onChanged: (v) => setState(() => _womenOnly = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Air Conditioning ❄️'),
                value: _hasAc,
                onChanged: (v) => setState(() => _hasAc = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Music Friendly 🎵'),
                value: _allowMusic,
                onChanged: (v) => setState(() => _allowMusic = v),
              ),
              const SizedBox(height: 24),

              AppButton(
                text: 'Publish Ride',
                isLoading: ridesState.isLoading,
                onPressed: _handlePublish,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
