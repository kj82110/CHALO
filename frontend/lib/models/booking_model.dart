import 'package:chalo/models/user_model.dart';

class PassengerInfo {
  final String name;
  final String? phone;
  final int? age;
  final String? gender;

  PassengerInfo({required this.name, this.phone, this.age, this.gender});

  factory PassengerInfo.fromJson(Map<String, dynamic> json) {
    return PassengerInfo(
      name: json['passenger_name'] ?? '',
      phone: json['passenger_phone'],
      age: json['age'],
      gender: json['gender'],
    );
  }
}

class BookingModel {
  final int id;
  final String bookingReference;
  final int rideId;
  final int passengerId;
  final int seatsBooked;
  final int totalPricePaise;
  final String status; // "pending", "confirmed", "rejected", "cancelled", "completed"
  final String? cancellationReason;
  final DateTime createdAt;
  final UserModel? passenger;
  final List<PassengerInfo> passengers;

  BookingModel({
    required this.id,
    required this.bookingReference,
    required this.rideId,
    required this.passengerId,
    required this.seatsBooked,
    required this.totalPricePaise,
    required this.status,
    this.cancellationReason,
    required this.createdAt,
    this.passenger,
    this.passengers = const [],
  });

  double get priceInRupees => (totalPricePaise / 100.0);

  factory BookingModel.fromJson(Map<String, dynamic> json) {
    return BookingModel(
      id: json['id'] ?? 0,
      bookingReference: json['booking_reference'] ?? '',
      rideId: json['ride_id'] ?? 0,
      passengerId: json['passenger_id'] ?? 0,
      seatsBooked: json['seats_booked'] ?? 1,
      totalPricePaise: json['total_price_paise'] ?? 0,
      status: json['status'] ?? 'pending',
      cancellationReason: json['cancellation_reason'],
      createdAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
      passenger: json['passenger'] != null ? UserModel.fromJson(json['passenger']) : null,
      passengers: (json['passengers'] as List<dynamic>?)
              ?.map((p) => PassengerInfo.fromJson(p))
              .toList() ??
          [],
    );
  }
}
