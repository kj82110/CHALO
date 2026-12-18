import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chalo/core/constants/app_colors.dart';
import 'package:chalo/providers/rides_provider.dart';
import 'package:chalo/widgets/ride_card.dart';
import 'package:chalo/screens/ride_details_screen.dart';
import 'package:chalo/screens/search_rides_screen.dart';

class PassengerDashboardScreen extends ConsumerStatefulWidget {
  const PassengerDashboardScreen({super.key});

  @override
  ConsumerState<PassengerDashboardScreen> createState() => _PassengerDashboardScreenState();
}

class _PassengerDashboardScreenState extends ConsumerState<PassengerDashboardScreen> {
  final List<Map<String, String>> _favouriteCorridors = [
    {'title': 'Campus Commute', 'from': 'Phagwara LPU Gate 1', 'to': 'Chandigarh Sector 17'},
    {'title': 'Weekend Trip', 'from': 'Jalandhar Bus Stand', 'to': 'Amritsar Golden Temple'},
    {'title': 'Office Shuttle', 'from': 'Mohali Phase 7', 'to': 'IT Park Chandigarh'},
  ];

  void _repeatSearch(String from, String to) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchRidesScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final ridesState = ref.watch(ridesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Passenger Hub')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Saved Favourite Routes
              const Text('Saved Favourite Corridors', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              SizedBox(
                height: 120,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _favouriteCorridors.length,
                  itemBuilder: (ctx, idx) {
                    final fav = _favouriteCorridors[idx];
                    return Container(
                      width: 220,
                      margin: const EdgeInsets.only(right: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.star, color: Colors.amber, size: 16),
                              const SizedBox(width: 6),
                              Text(fav['title']!, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            ],
                          ),
                          Text('${fav['from']} ➔ ${fav['to']}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondaryLight), maxLines: 2, overflow: TextOverflow.ellipsis),
                          InkWell(
                            onTap: () => _repeatSearch(fav['from']!, fav['to']!),
                            child: const Text('Search again ➔', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary)),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),

              // Recommended Rides feed
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Rides Near You', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  TextButton(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchRidesScreen())),
                    child: const Text('Search', style: TextStyle(color: AppColors.primary)),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              if (ridesState.searchResults.isEmpty)
                const Center(child: Padding(padding: EdgeInsets.all(32), child: Text('No active rides in this area.')))
              else
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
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
                                RideDetailsScreen(ride: match.ride),
                          ),
                        );
                      },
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
