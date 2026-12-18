import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:chalo/core/constants/app_colors.dart';
import 'package:chalo/models/ride_model.dart';
import 'package:chalo/providers/bookings_provider.dart';
import 'package:chalo/widgets/app_button.dart';
import 'package:chalo/screens/chat_screen.dart';

class RideDetailsScreen extends ConsumerStatefulWidget {
  final RideModel ride;

  const RideDetailsScreen({super.key, required this.ride});

  @override
  ConsumerState<RideDetailsScreen> createState() => _RideDetailsScreenState();
}

class _RideDetailsScreenState extends ConsumerState<RideDetailsScreen> {
  int _seatsToBook = 1;
  bool _isBooking = false;

  Future<void> _handleBookSeats() async {
    setState(() => _isBooking = true);
    final ok = await ref.read(bookingsProvider.notifier).createBooking(
          rideId: widget.ride.id,
          seatsBooked: _seatsToBook,
        );
    if (!mounted) return;
    setState(() => _isBooking = false);

    if (ok) {
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Booking Request Placed! 🎉'),
          content: Text(
            widget.ride.bookingMode == 'instant'
                ? 'Your seat has been instantly confirmed! You can now coordinate with the driver in Chat.'
                : 'Your booking request was submitted. The driver will review and confirm shortly.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pop(context);
              },
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } else {
      final err = ref.read(bookingsProvider).errorMessage ??
          'Unable to complete booking. Please try again.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err), backgroundColor: AppColors.error),
      );
    }
  }

  void _callDriver() async {
    final phone = widget.ride.driver?.phone ?? '';
    if (phone.isNotEmpty) {
      final uri = Uri.parse('tel:$phone');
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ride = widget.ride;

    return Scaffold(
      appBar: AppBar(title: const Text('Ride Details')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Route Corridor Overview
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.circle,
                            size: 14, color: AppColors.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(ride.pickupTitle,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 16)),
                        ),
                      ],
                    ),
                    if (ride.stops.isNotEmpty) ...[
                      Padding(
                        padding:
                            const EdgeInsets.only(left: 6, top: 4, bottom: 4),
                        child: Row(
                          children: [
                            Container(
                                width: 2,
                                height: 20,
                                color: AppColors.primary.withValues(alpha: 0.4)),
                            const SizedBox(width: 16),
                            Text(
                              'Via ${ride.stops.first.stopTitle}',
                              style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondaryLight,
                                  fontStyle: FontStyle.italic),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.location_on,
                            size: 16, color: AppColors.error),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(ride.destinationTitle,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 16)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Metrics & Schedule
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildMetric(Icons.schedule, 'Departure',
                      DateFormat('hh:mm a').format(ride.departureTime)),
                  _buildMetric(Icons.route, 'Distance',
                      '${ride.estimatedDistanceKm.toStringAsFixed(0)} km'),
                  _buildMetric(Icons.timer_outlined, 'Duration',
                      '${ride.estimatedDurationMinutes} mins'),
                ],
              ),
              const Divider(height: 36),

              // Driver Information & Direct Actions
              const Text('Driver Information',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                    child: Text(
                      ride.driver?.fullName.isNotEmpty == true
                          ? ride.driver!.fullName[0]
                          : 'D',
                      style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(ride.driver?.fullName ?? 'Driver',
                                style: const TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.bold)),
                            if (ride.driver?.isVerified == true) ...[
                              const SizedBox(width: 6),
                              const Icon(Icons.verified,
                                  size: 16, color: AppColors.primary),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.star,
                                size: 16, color: Colors.amber),
                            const SizedBox(width: 4),
                            Text(
                              '${(ride.driver?.displayRating ?? 5.0).toStringAsFixed(1)} ★ (${ride.driver?.ratingCount ?? 0} reviews)',
                              style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondaryLight),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    icon: const Icon(Icons.chat_bubble_outline),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ChatScreen(
                              rideId: ride.id,
                              title:
                                  'Chat with ${ride.driver?.fullName ?? "Driver"}'),
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    icon: const Icon(Icons.phone_outlined),
                    onPressed: _callDriver,
                  ),
                ],
              ),
              const Divider(height: 36),

              // Ride Preferences & Amenities
              const Text('Preferences & Amenities',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (ride.hasAc) _buildChip('AC Available ❄️'),
                  if (ride.allowMusic) _buildChip('Music 🎵'),
                  if (ride.womenOnly) _buildChip('Women-Only 👩'),
                  if (ride.allowPets) _buildChip('Pets Allowed 🐾'),
                  _buildChip('Luggage: ${ride.luggageSize.toUpperCase()} 🧳'),
                  _buildChip(ride.bookingMode == 'instant'
                      ? 'Instant Booking ⚡'
                      : 'Manual Approval ⏳'),
                ],
              ),
              const SizedBox(height: 32),

              // Booking Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Contribution per seat:',
                            style: TextStyle(fontSize: 14)),
                        Text(
                          '₹${ride.priceInRupees.toStringAsFixed(0)}',
                          style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Number of seats:',
                            style: TextStyle(fontSize: 14)),
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.remove_circle_outline),
                              onPressed: _seatsToBook > 1
                                  ? () => setState(() => _seatsToBook--)
                                  : null,
                            ),
                            Text('$_seatsToBook',
                                style: const TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.bold)),
                            IconButton(
                              icon: const Icon(Icons.add_circle_outline),
                              onPressed: _seatsToBook < ride.availableSeats
                                  ? () => setState(() => _seatsToBook++)
                                  : null,
                            ),
                          ],
                        ),
                      ],
                    ),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total Contribution:',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold)),
                        Text(
                          '₹${(ride.priceInRupees * _seatsToBook).toStringAsFixed(0)}',
                          style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: AppColors.primary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    AppButton(
                      text: ride.bookingMode == 'instant'
                          ? 'Book Seats Instantly ⚡'
                          : 'Request to Book',
                      isLoading: _isBooking,
                      onPressed:
                          ride.availableSeats > 0 ? _handleBookSeats : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetric(IconData icon, String label, String val) {
    return Column(
      children: [
        Icon(icon, size: 22, color: AppColors.primary),
        const SizedBox(height: 6),
        Text(label,
            style: const TextStyle(
                fontSize: 11, color: AppColors.textSecondaryLight)),
        const SizedBox(height: 2),
        Text(val,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(label,
          style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.primary)),
    );
  }
}
