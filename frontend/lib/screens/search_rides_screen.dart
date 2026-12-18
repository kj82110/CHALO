import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chalo/core/constants/app_colors.dart';
import 'package:chalo/providers/rides_provider.dart';
import 'package:chalo/widgets/ride_card.dart';
import 'package:chalo/screens/ride_details_screen.dart';

class SearchRidesScreen extends ConsumerStatefulWidget {
  const SearchRidesScreen({super.key});

  @override
  ConsumerState<SearchRidesScreen> createState() => _SearchRidesScreenState();
}

class _SearchRidesScreenState extends ConsumerState<SearchRidesScreen> {
  final _pickupController =
      TextEditingController(text: 'Phagwara (LPU Main Gate)');
  final _destController = TextEditingController(text: 'Chandigarh Sector 17');

  double _pickupLat = 31.2240;
  double _pickupLng = 75.7708;
  double _destLat = 30.7398;
  double _destLng = 76.7827;

  int _seatsNeeded = 1;
  bool _womenOnlyFilter = false;
  bool _acFilter = false;

  void _performSearch() {
    ref.read(ridesProvider.notifier).searchAndMatchRides(
          pickupLat: _pickupLat,
          pickupLng: _pickupLng,
          destLat: _destLat,
          destLng: _destLng,
          seatsNeeded: _seatsNeeded,
          womenOnly: _womenOnlyFilter ? true : null,
          hasAc: _acFilter ? true : null,
        );
  }

  void _swapLocations() {
    setState(() {
      final tempText = _pickupController.text;
      _pickupController.text = _destController.text;
      _destController.text = tempText;

      final tempLat = _pickupLat;
      final tempLng = _pickupLng;
      _pickupLat = _destLat;
      _pickupLng = _destLng;
      _destLat = tempLat;
      _destLng = tempLng;
    });
    _performSearch();
  }

  @override
  Widget build(BuildContext context) {
    final ridesState = ref.watch(ridesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Search Rides')),
      body: SafeArea(
        child: Column(
          children: [
            // Search Input Header Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                border: const Border(
                    bottom: BorderSide(color: AppColors.borderLight)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Column(
                        children: [
                          const Icon(Icons.circle,
                              size: 12, color: AppColors.primary),
                          Container(
                              width: 2,
                              height: 32,
                              color: AppColors.primary.withValues(alpha: 0.3)),
                          const Icon(Icons.location_on,
                              size: 14, color: AppColors.error),
                        ],
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          children: [
                            TextField(
                              controller: _pickupController,
                              style: const TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w600),
                              decoration: const InputDecoration(
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                hintText: 'Enter Pickup Location',
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _destController,
                              style: const TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w600),
                              decoration: const InputDecoration(
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                hintText: 'Enter Destination',
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.swap_vert,
                            color: AppColors.primary),
                        onPressed: _swapLocations,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Filter Chips (Seats, Women-Only, AC)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FilterChip(
                          selected: _seatsNeeded > 1,
                          label: Text(
                              '$_seatsNeeded Seat${_seatsNeeded > 1 ? "s" : ""}'),
                          onSelected: (_) {
                            setState(() {
                              _seatsNeeded = (_seatsNeeded % 4) + 1;
                            });
                            _performSearch();
                          },
                        ),
                        const SizedBox(width: 8),
                        FilterChip(
                          selected: _womenOnlyFilter,
                          label: const Text('Women-Only 👩'),
                          selectedColor: AppColors.primary.withValues(alpha: 0.15),
                          onSelected: (val) {
                            setState(() => _womenOnlyFilter = val);
                            _performSearch();
                          },
                        ),
                        const SizedBox(width: 8),
                        FilterChip(
                          selected: _acFilter,
                          label: const Text('AC Only ❄️'),
                          selectedColor: AppColors.primary.withValues(alpha: 0.15),
                          onSelected: (val) {
                            setState(() => _acFilter = val);
                            _performSearch();
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Search Results Feed
            Expanded(
              child: ridesState.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : ridesState.searchResults.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.directions_car_filled_outlined,
                                  size: 64,
                                  color: Colors.grey.withValues(alpha: 0.4)),
                              const SizedBox(height: 12),
                              const Text('No rides matching this corridor',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(height: 6),
                              const Text(
                                  'Try adjusting your detour threshold or schedule',
                                  style: TextStyle(
                                      color: AppColors.textSecondaryLight)),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: ridesState.searchResults.length,
                          itemBuilder: (ctx, idx) {
                            final match = ridesState.searchResults[idx];
                            return RideCard(
                              ride: match.ride,
                              matchScore: match.matchScore,
                              matchExplanation: match.matchExplanation,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) =>
                                          RideDetailsScreen(ride: match.ride)),
                                );
                              },
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
