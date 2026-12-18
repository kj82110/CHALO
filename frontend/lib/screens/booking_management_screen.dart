import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:chalo/core/constants/app_colors.dart';
import 'package:chalo/providers/bookings_provider.dart';
import 'package:chalo/models/booking_model.dart';
import 'package:chalo/widgets/status_badge.dart';
import 'package:chalo/screens/chat_screen.dart';

class BookingManagementScreen extends ConsumerStatefulWidget {
  const BookingManagementScreen({super.key});

  @override
  ConsumerState<BookingManagementScreen> createState() =>
      _BookingManagementScreenState();
}

class _BookingManagementScreenState
    extends ConsumerState<BookingManagementScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(bookingsProvider.notifier).fetchMyBookings();
      ref.read(bookingsProvider.notifier).fetchDriverRequests();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _showCancelDialog(int bookingId) {
    final reasonController = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Cancel Booking?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
                'Are you sure you want to cancel this booking? Confirmed seats will be returned to the ride pool.'),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              decoration:
                  const InputDecoration(labelText: 'Reason for cancellation'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Back')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () async {
              Navigator.pop(context);
              await ref
                  .read(bookingsProvider.notifier)
                  .cancelBooking(bookingId, reason: reasonController.text);
            },
            child: const Text('Confirm Cancel'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bookingsState = ref.watch(bookingsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Booking Management'),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primary,
          labelColor: AppColors.primary,
          tabs: [
            Tab(text: 'My Rides (${bookingsState.myBookings.length})'),
            Tab(
                text:
                    'Driver Requests (${bookingsState.driverRequests.length})'),
          ],
        ),
      ),
      body: SafeArea(
        child: TabBarView(
          controller: _tabController,
          children: [
            // TAB 1: PASSENGER BOOKINGS
            RefreshIndicator(
              onRefresh: () =>
                  ref.read(bookingsProvider.notifier).fetchMyBookings(),
              child: bookingsState.myBookings.isEmpty
                  ? const Center(
                      child: Text(
                          'No bookings yet. Search rides to book your journey.'))
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: bookingsState.myBookings.length,
                      itemBuilder: (ctx, idx) {
                        final b = bookingsState.myBookings[idx];
                        return _buildBookingCard(b, isDriverView: false);
                      },
                    ),
            ),

            // TAB 2: DRIVER REQUESTS
            RefreshIndicator(
              onRefresh: () =>
                  ref.read(bookingsProvider.notifier).fetchDriverRequests(),
              child: bookingsState.driverRequests.isEmpty
                  ? const Center(
                      child: Text('No pending passenger booking requests.'))
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: bookingsState.driverRequests.length,
                      itemBuilder: (ctx, idx) {
                        final b = bookingsState.driverRequests[idx];
                        return _buildBookingCard(b, isDriverView: true);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBookingCard(BookingModel b, {required bool isDriverView}) {
    final dateStr = DateFormat('EEE, d MMM • hh:mm a').format(b.createdAt);

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(b.bookingReference,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: AppColors.primary)),
                StatusBadge(status: b.status),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              isDriverView
                  ? 'Passenger: ${b.passenger?.fullName ?? "Passenger"}'
                  : 'Booked: ${b.seatsBooked} seat(s)',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 4),
            Text(
              'Total Contribution: ₹${b.priceInRupees.toStringAsFixed(0)}',
              style: const TextStyle(
                  fontSize: 14, color: AppColors.textSecondaryLight),
            ),
            const SizedBox(height: 4),
            Text(
              'Requested on $dateStr',
              style: const TextStyle(
                  fontSize: 12, color: AppColors.textSecondaryLight),
            ),
            const SizedBox(height: 14),

            // Actions row
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  style:
                      OutlinedButton.styleFrom(minimumSize: const Size(80, 36)),
                  icon: const Icon(Icons.chat_bubble_outline, size: 14),
                  label: const Text('Chat', style: TextStyle(fontSize: 12)),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChatScreen(
                            rideId: b.rideId, title: 'Ride Coordination'),
                      ),
                    );
                  },
                ),
                if (isDriverView && b.status == 'pending') ...[
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        minimumSize: const Size(80, 36)),
                    onPressed: () async {
                      final ok = await ref
                          .read(bookingsProvider.notifier)
                          .approveBooking(b.id);
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(ok
                              ? 'Booking approved!'
                              : 'Could not approve booking (seats may be full).'),
                        ),
                      );
                    },
                    child: const Text('Approve',
                        style: TextStyle(fontSize: 12, color: Colors.white)),
                  ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        side: const BorderSide(color: AppColors.error),
                        minimumSize: const Size(70, 36)),
                    onPressed: () async {
                      final ok = await ref
                          .read(bookingsProvider.notifier)
                          .rejectBooking(b.id);
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(ok
                              ? 'Booking rejected.'
                              : 'Could not reject booking.'),
                        ),
                      );
                    },
                    child: const Text('Reject', style: TextStyle(fontSize: 12)),
                  ),
                ] else if (!isDriverView &&
                    (b.status == 'pending' || b.status == 'confirmed')) ...[
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        side: const BorderSide(color: AppColors.error),
                        minimumSize: const Size(80, 36)),
                    onPressed: () => _showCancelDialog(b.id),
                    child: const Text('Cancel', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
