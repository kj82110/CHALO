import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chalo/core/constants/app_colors.dart';
import 'package:chalo/providers/rides_provider.dart';
import 'package:chalo/providers/bookings_provider.dart';
import 'package:chalo/widgets/ride_card.dart';
import 'package:chalo/screens/publish_ride_screen.dart';
import 'package:chalo/screens/ride_details_screen.dart';
import 'package:chalo/screens/vehicle_management_screen.dart';

class DriverDashboardScreen extends ConsumerStatefulWidget {
  const DriverDashboardScreen({super.key});

  @override
  ConsumerState<DriverDashboardScreen> createState() => _DriverDashboardScreenState();
}

class _DriverDashboardScreenState extends ConsumerState<DriverDashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(ridesProvider.notifier).fetchMyPublishedRides();
      ref.read(bookingsProvider.notifier).fetchDriverRequests();
    });
  }

  @override
  Widget build(BuildContext context) {
    final ridesState = ref.watch(ridesProvider);
    final bookingsState = ref.watch(bookingsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Driver Dashboard')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Earnings & Metric Stats
              Row(
                children: [
                  Expanded(
                    child: _buildStatCard('Published Rides', '${ridesState.myPublishedRides.length}', Icons.directions_car, AppColors.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildStatCard('Pending Requests', '${bookingsState.driverRequests.where((b) => b.status == "pending").length}', Icons.pending_actions, AppColors.warning),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Action buttons
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.add, color: Colors.white),
                      label: const Text('Publish New Ride', style: TextStyle(color: Colors.white)),
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PublishRideScreen())),
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.garage_outlined),
                    label: const Text('My Vehicles'),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const VehicleManagementScreen())),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Active Published Rides
              const Text('My Active Rides', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              if (ridesState.myPublishedRides.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: Text('No published rides yet. Tap above to offer a ride!')),
                )
              else
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: ridesState.myPublishedRides.length,
                  itemBuilder: (ctx, idx) {
                    final r = ridesState.myPublishedRides[idx];
                    return Column(
                      children: [
                        RideCard(
                          ride: r,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => RideDetailsScreen(ride: r),
                              ),
                            );
                          },
                        ),
                        if (r.status == 'published')
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              icon: const Icon(Icons.cancel_outlined,
                                  size: 16, color: AppColors.error),
                              label: const Text('Cancel Ride',
                                  style: TextStyle(
                                      color: AppColors.error, fontSize: 12)),
                              onPressed: () async {
                                final ok = await ref
                                    .read(ridesProvider.notifier)
                                    .cancelRide(r.id,
                                        reason: 'Cancelled by driver');
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(ok
                                        ? 'Ride cancelled.'
                                        : 'Failed to cancel ride.'),
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard(String title, String val, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 10),
          Text(val, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: color)),
          const SizedBox(height: 2),
          Text(title, style: const TextStyle(fontSize: 12, color: AppColors.textSecondaryLight)),
        ],
      ),
    );
  }
}
