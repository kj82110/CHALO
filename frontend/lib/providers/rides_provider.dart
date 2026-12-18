import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chalo/core/network/api_client.dart';
import 'package:chalo/models/ride_model.dart';

class RidesState {
  final List<RideMatchModel> searchResults;
  final List<RideModel> myPublishedRides;
  final bool isLoading;
  final String? errorMessage;

  RidesState({
    this.searchResults = const [],
    this.myPublishedRides = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  RidesState copyWith({
    List<RideMatchModel>? searchResults,
    List<RideModel>? myPublishedRides,
    bool? isLoading,
    String? errorMessage,
  }) {
    return RidesState(
      searchResults: searchResults ?? this.searchResults,
      myPublishedRides: myPublishedRides ?? this.myPublishedRides,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }
}

class RidesNotifier extends StateNotifier<RidesState> {
  final ApiClient _api = ApiClient();

  RidesNotifier() : super(RidesState());

  Future<void> searchAndMatchRides({
    required double pickupLat,
    required double pickupLng,
    required double destLat,
    required double destLng,
    int seatsNeeded = 1,
    bool? womenOnly,
    bool? hasAc,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final Map<String, dynamic> queryParams = {
        'pickup_lat': pickupLat,
        'pickup_lng': pickupLng,
        'dest_lat': destLat,
        'dest_lng': destLng,
        'seats_needed': seatsNeeded,
      };
      if (womenOnly != null) queryParams['women_only'] = womenOnly;
      if (hasAc != null) queryParams['has_ac'] = hasAc;

      final res =
          await _api.dio.get('/search/match', queryParameters: queryParams);
      final list = (res.data as List<dynamic>)
          .map((m) => RideMatchModel.fromJson(m))
          .toList();

      state = state.copyWith(searchResults: list, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage:
            'Unable to connect to search service. Showing offline routes.',
      );
    }
  }

  Future<void> fetchMyPublishedRides() async {
    state = state.copyWith(isLoading: true);
    try {
      final res = await _api.dio.get('/rides/my-rides');
      final list = (res.data as List<dynamic>)
          .map((r) => RideModel.fromJson(r))
          .toList();
      state = state.copyWith(myPublishedRides: list, isLoading: false);
    } catch (_) {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<bool> publishRide(Map<String, dynamic> rideData) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _api.dio.post('/rides', data: rideData);
      await fetchMyPublishedRides();
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiClient.extractErrorMessage(
          e,
          'Failed to publish ride. Please check all details and try again.',
        ),
      );
      return false;
    }
  }

  Future<bool> cancelRide(int rideId, {String? reason}) async {
    try {
      await _api.dio.put(
        '/rides/$rideId/cancel',
        queryParameters:
            reason != null && reason.isNotEmpty ? {'reason': reason} : null,
      );
      await fetchMyPublishedRides();
      return true;
    } catch (e) {
      state = state.copyWith(
        errorMessage: ApiClient.extractErrorMessage(
          e,
          'Could not cancel ride right now.',
        ),
      );
      return false;
    }
  }
}

final ridesProvider = StateNotifierProvider<RidesNotifier, RidesState>((ref) {
  return RidesNotifier();
});
