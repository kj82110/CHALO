import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:chalo/core/constants/app_colors.dart';
import 'package:chalo/models/ride_model.dart';

class RideCard extends StatelessWidget {
  final RideModel ride;
  final int? matchScore;
  final String? matchExplanation;
  final VoidCallback onTap;

  const RideCard({
    super.key,
    required this.ride,
    this.matchScore,
    this.matchExplanation,
    required this.onTap,
  });

  String _formatStatus(String raw) {
    switch (raw.toLowerCase()) {
      case 'published':
        return 'Available';
      case 'fully_booked':
        return 'Full';
      case 'in_progress':
        return 'In Progress';
      case 'completed':
        return 'Completed';
      case 'cancelled':
        return 'Cancelled';
      default:
        return raw;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dateStr = DateFormat('EEE, d MMM').format(ride.departureTime.toLocal());
    final timeStr = DateFormat('hh:mm a').format(ride.departureTime.toLocal());
    final driverName = ride.driver?.fullName ?? 'Verified Driver';
    final initial = driverName.isNotEmpty ? driverName[0].toUpperCase() : 'D';
    final photoUrl = ride.driver?.profilePhotoUrl;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 1.5,
      shadowColor: Colors.black.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : AppColors.borderLight,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top row: Date/Time + Status/Demo badges + Price
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.calendar_today_outlined,
                                size: 14, color: AppColors.primary),
                            const SizedBox(width: 5),
                            Text(
                              '$dateStr • $timeStr',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 12.5),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: ride.status == 'published'
                                ? AppColors.success.withValues(alpha: 0.12)
                                : Colors.orange.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            _formatStatus(ride.status),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: ride.status == 'published'
                                  ? AppColors.success
                                  : AppColors.warning,
                            ),
                          ),
                        ),
                        if (ride.isDemo)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.blueGrey.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Demo Route',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Colors.blueGrey,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '₹${ride.priceInRupees.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          color: AppColors.primary,
                        ),
                      ),
                      const Text(
                        'per seat',
                        style: TextStyle(
                            fontSize: 10, color: AppColors.textSecondaryLight),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Route Corridor Timeline (Origin -> Stop -> Destination)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Column(
                      children: [
                        const Icon(Icons.circle,
                            size: 11, color: AppColors.primary),
                        Container(
                          width: 2,
                          height: ride.stops.isNotEmpty ? 34 : 24,
                          color: AppColors.primary.withValues(alpha: 0.35),
                        ),
                        const Icon(Icons.location_on,
                            size: 14, color: AppColors.error),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ride.pickupTitle,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 14.5),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (ride.stops.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            'Via ${ride.stops.first.stopTitle}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontStyle: FontStyle.italic,
                              color: AppColors.textSecondaryLight,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                        ] else
                          const SizedBox(height: 10),
                        Text(
                          ride.destinationTitle,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 14.5),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Driver, Vehicle & Seats Row
              Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                    backgroundImage: (photoUrl != null && photoUrl.isNotEmpty)
                        ? NetworkImage(photoUrl)
                        : null,
                    child: (photoUrl == null || photoUrl.isEmpty)
                        ? Text(
                            initial,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                driverName,
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w700),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (ride.driver?.isVerified == true) ...[
                              const SizedBox(width: 4),
                              const Icon(Icons.verified,
                                  size: 14, color: AppColors.primary),
                            ],
                          ],
                        ),
                        if (ride.vehicle != null)
                          Text(
                            ride.vehicle!.displayLabel,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondaryLight,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.surfaceDark : AppColors.tagBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${ride.availableSeats} seat${ride.availableSeats == 1 ? "" : "s"} left',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.tagText,
                      ),
                    ),
                  ),
                ],
              ),

              // Compact amenity tags
              if (ride.womenOnly || ride.hasAc || ride.bookingMode == 'instant') ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    if (ride.bookingMode == 'instant')
                      _miniTag(Icons.bolt, 'Instant Book', AppColors.primary),
                    if (ride.hasAc)
                      _miniTag(Icons.ac_unit, 'AC', AppColors.textSecondaryLight),
                    if (ride.womenOnly)
                      _miniTag(Icons.female, 'Women-Only', const Color(0xFFC2185B)),
                  ],
                ),
              ],

              // Optional Match Score & Explanation Pill
              if (matchScore != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.accentLight.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: AppColors.accent.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.auto_awesome,
                          size: 16, color: AppColors.primary),
                      const SizedBox(width: 6),
                      Text(
                        '$matchScore% Match: ',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          matchExplanation ??
                              'Optimal route overlap and compatible timing.',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textPrimaryLight,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _miniTag(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
