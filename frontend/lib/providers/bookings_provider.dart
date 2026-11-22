import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chalo/core/network/api_client.dart';
import 'package:chalo/models/booking_model.dart';

class BookingsState {
  final List<BookingModel> myBookings;
  final List<BookingModel> driverRequests;
  final bool isLoading;
  final String? errorMessage;

  BookingsState({
    this.myBookings = const [],
    this.driverRequests = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  BookingsState copyWith({
    List<BookingModel>? myBookings,
    List<BookingModel>? driverRequests,
    bool? isLoading,
    String? errorMessage,
  }) {
    return BookingsState(
      myBookings: myBookings ?? this.myBookings,
      driverRequests: driverRequests ?? this.driverRequests,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }
}

class BookingsNotifier extends StateNotifier<BookingsState> {
  final ApiClient _api = ApiClient();

  BookingsNotifier() : super(BookingsState());

  Future<void> fetchMyBookings() async {
    state = state.copyWith(isLoading: true);
    try {
      final res = await _api.dio.get('/bookings/my');
      final list = (res.data as List<dynamic>)
          .map((b) => BookingModel.fromJson(b))
          .toList();
      state = state.copyWith(myBookings: list, isLoading: false);
    } catch (_) {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> fetchDriverRequests() async {
    state = state.copyWith(isLoading: true);
    try {
      final res = await _api.dio.get('/bookings/driver-requests');
      final list = (res.data as List<dynamic>)
          .map((b) => BookingModel.fromJson(b))
          .toList();
      state = state.copyWith(driverRequests: list, isLoading: false);
    } catch (_) {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<bool> createBooking({
    required int rideId,
    int seatsBooked = 1,
    List<Map<String, dynamic>>? passengers,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _api.dio.post('/bookings', data: {
        'ride_id': rideId,
        'seats_booked': seatsBooked,
        'passengers': passengers ?? [],
      });
      await fetchMyBookings();
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to complete booking. Seats may no longer be available.',
      );
      return false;
    }
  }

  Future<bool> approveBooking(int bookingId) async {
    try {
      await _api.dio.put('/bookings/$bookingId/approve');
      await fetchDriverRequests();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> rejectBooking(int bookingId, {String? reason}) async {
    try {
      await _api.dio.put('/bookings/$bookingId/reject', queryParameters: {'reason': reason});
      await fetchDriverRequests();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> cancelBooking(int bookingId, {String? reason}) async {
    try {
      await _api.dio.put('/bookings/$bookingId/cancel', queryParameters: {'reason': reason});
      await fetchMyBookings();
      return true;
    } catch (_) {
      return false;
    }
  }
}

final bookingsProvider = StateNotifierProvider<BookingsNotifier, BookingsState>((ref) {
  return BookingsNotifier();
});
