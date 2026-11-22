import 'package:chalo/models/user_model.dart';

class RideStopModel {
  final int id;
  final int stopOrder;
  final String stopTitle;
  final double latitude;
  final double longitude;
  final int priceFromPickupPaise;

  RideStopModel({
    required this.id,
    required this.stopOrder,
    required this.stopTitle,
    required this.latitude,
    required this.longitude,
    required this.priceFromPickupPaise,
  });

  factory RideStopModel.fromJson(Map<String, dynamic> json) {
    return RideStopModel(
      id: json['id'] ?? 0,
      stopOrder: json['stop_order'] ?? 0,
      stopTitle: json['stop_title'] ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      priceFromPickupPaise: json['price_from_pickup_paise'] ?? 0,
    );
  }
}

class RideModel {
  final int id;
  final int driverId;
  final int vehicleId;
  final String pickupTitle;
  final double pickupLatitude;
  final double pickupLongitude;
  final String destinationTitle;
  final double destinationLatitude;
  final double destinationLongitude;
  final DateTime departureTime;
  final double estimatedDistanceKm;
  final int estimatedDurationMinutes;
  final int totalSeats;
  final int availableSeats;
  final int pricePerSeatPaise;
  final String bookingMode; // "instant" or "manual_approval"
  final String status;      // "published", "in_progress", "completed", "cancelled"
  final bool allowSmoking;
  final bool allowMusic;
  final bool allowPets;
  final bool hasAc;
  final String luggageSize;
  final bool womenOnly;
  final UserModel? driver;
  final List<RideStopModel> stops;

  RideModel({
    required this.id,
    required this.driverId,
    required this.vehicleId,
    required this.pickupTitle,
    required this.pickupLatitude,
    required this.pickupLongitude,
    required this.destinationTitle,
    required this.destinationLatitude,
    required this.destinationLongitude,
    required this.departureTime,
    required this.estimatedDistanceKm,
    required this.estimatedDurationMinutes,
    required this.totalSeats,
    required this.availableSeats,
    required this.pricePerSeatPaise,
    required this.bookingMode,
    required this.status,
    this.allowSmoking = false,
    this.allowMusic = true,
    this.allowPets = false,
    this.hasAc = true,
    this.luggageSize = 'medium',
    this.womenOnly = false,
    this.driver,
    this.stops = const [],
  });

  double get priceInRupees => (pricePerSeatPaise / 100.0);

  factory RideModel.fromJson(Map<String, dynamic> json) {
    return RideModel(
      id: json['id'] ?? 0,
      driverId: json['driver_id'] ?? 0,
      vehicleId: json['vehicle_id'] ?? 0,
      pickupTitle: json['pickup_title'] ?? '',
      pickupLatitude: (json['pickup_latitude'] as num?)?.toDouble() ?? 0.0,
      pickupLongitude: (json['pickup_longitude'] as num?)?.toDouble() ?? 0.0,
      destinationTitle: json['destination_title'] ?? '',
      destinationLatitude: (json['destination_latitude'] as num?)?.toDouble() ?? 0.0,
      destinationLongitude: (json['destination_longitude'] as num?)?.toDouble() ?? 0.0,
      departureTime: DateTime.tryParse(json['departure_time'] ?? '') ?? DateTime.now(),
      estimatedDistanceKm: (json['estimated_distance_km'] as num?)?.toDouble() ?? 0.0,
      estimatedDurationMinutes: json['estimated_duration_minutes'] ?? 0,
      totalSeats: json['total_seats'] ?? 4,
      availableSeats: json['available_seats'] ?? 4,
      pricePerSeatPaise: json['price_per_seat_paise'] ?? 0,
      bookingMode: json['booking_mode'] ?? 'manual_approval',
      status: json['status'] ?? 'published',
      allowSmoking: json['allow_smoking'] ?? false,
      allowMusic: json['allow_music'] ?? true,
      allowPets: json['allow_pets'] ?? false,
      hasAc: json['has_ac'] ?? true,
      luggageSize: json['luggage_size'] ?? 'medium',
      womenOnly: json['women_only'] ?? false,
      driver: json['driver'] != null ? UserModel.fromJson(json['driver']) : null,
      stops: (json['stops'] as List<dynamic>?)
              ?.map((s) => RideStopModel.fromJson(s))
              .toList() ??
          [],
    );
  }
}

class RideMatchModel {
  final RideModel ride;
  final int matchScore; // 0 to 100%
  final String matchExplanation;
  final double pickupDistanceKm;
  final double destinationDistanceKm;
  final double estimatedDetourKm;
  final String suggestedPickupPoint;
  final String suggestedDropoffPoint;

  RideMatchModel({
    required this.ride,
    required this.matchScore,
    required this.matchExplanation,
    required this.pickupDistanceKm,
    required this.destinationDistanceKm,
    required this.estimatedDetourKm,
    required this.suggestedPickupPoint,
    required this.suggestedDropoffPoint,
  });

  factory RideMatchModel.fromJson(Map<String, dynamic> json) {
    return RideMatchModel(
      ride: RideModel.fromJson(json['ride']),
      matchScore: json['match_score'] ?? 0,
      matchExplanation: json['match_explanation'] ?? '',
      pickupDistanceKm: (json['pickup_distance_km'] as num?)?.toDouble() ?? 0.0,
      destinationDistanceKm: (json['destination_distance_km'] as num?)?.toDouble() ?? 0.0,
      estimatedDetourKm: (json['estimated_detour_km'] as num?)?.toDouble() ?? 0.0,
      suggestedPickupPoint: json['suggested_pickup_point'] ?? '',
      suggestedDropoffPoint: json['suggested_dropoff_point'] ?? '',
    );
  }
}
