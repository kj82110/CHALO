import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chalo/core/network/api_client.dart';
import 'package:chalo/models/ride_model.dart';

class RidesState {
  final List<RideMatchModel> searchResults;
  final List<RideModel> discoverRides;
  final List<RideModel> myPublishedRides;
  final bool isLoading;
  final bool isDiscoverLoading;
  final String? errorMessage;

  RidesState({
    this.searchResults = const [],
    this.discoverRides = const [],
    this.myPublishedRides = const [],
    this.isLoading = false,
    this.isDiscoverLoading = false,
    this.errorMessage,
  });

  RidesState copyWith({
    List<RideMatchModel>? searchResults,
    List<RideModel>? discoverRides,
    List<RideModel>? myPublishedRides,
    bool? isLoading,
    bool? isDiscoverLoading,
    String? errorMessage,
  }) {
    return RidesState(
      searchResults: searchResults ?? this.searchResults,
      discoverRides: discoverRides ?? this.discoverRides,
      myPublishedRides: myPublishedRides ?? this.myPublishedRides,
      isLoading: isLoading ?? this.isLoading,
      isDiscoverLoading: isDiscoverLoading ?? this.isDiscoverLoading,
      errorMessage: errorMessage,
    );
  }
}

class RidesNotifier extends StateNotifier<RidesState> {
  final ApiClient _api = ApiClient();

  RidesNotifier() : super(RidesState());

  Future<void> fetchDiscoverRides({
    String? pickupQuery,
    String? destinationQuery,
    String? date,
    int? maxPricePaise,
    int minSeats = 1,
    bool? womenOnly,
    bool? hasAc,
    String sortBy = 'departure_asc',
  }) async {
    state = state.copyWith(isDiscoverLoading: true, errorMessage: null);
    try {
      final Map<String, dynamic> params = {
        'min_seats': minSeats,
        'sort_by': sortBy,
        'include_demo': true,
      };
      if (pickupQuery != null && pickupQuery.trim().isNotEmpty) {
        params['pickup_query'] = pickupQuery.trim();
      }
      if (destinationQuery != null && destinationQuery.trim().isNotEmpty) {
        params['destination_query'] = destinationQuery.trim();
      }
      if (date != null && date.trim().isNotEmpty) {
        params['date'] = date.trim();
      }
      if (maxPricePaise != null) {
        params['max_price_paise'] = maxPricePaise;
      }
      if (womenOnly == true) params['women_only'] = true;
      if (hasAc == true) params['has_ac'] = true;

      final res = await _api.dio.get('/rides/discover', queryParameters: params);
      final list = (res.data as List<dynamic>)
          .map((r) => RideModel.fromJson(r as Map<String, dynamic>))
          .toList();

      state = state.copyWith(discoverRides: list, isDiscoverLoading: false);
    } catch (e) {
      state = state.copyWith(
        isDiscoverLoading: false,
        errorMessage: ApiClient.extractErrorMessage(
          e,
          'Unable to load upcoming rides.',
        ),
      );
    }
  }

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
        errorMessage: ApiClient.extractErrorMessage(
          e,
          'Unable to connect to search service.',
        ),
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
      await fetchDiscoverRides();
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
      await fetchDiscoverRides();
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
