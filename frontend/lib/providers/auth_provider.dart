import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chalo/core/network/api_client.dart';
import 'package:chalo/core/services/push_notification_service.dart';
import 'package:chalo/core/services/realtime_service.dart';
import 'package:chalo/core/storage/storage_service.dart';
import 'package:chalo/models/user_model.dart';

class AuthState {
  final UserModel? user;
  final bool isLoading;
  final String? errorMessage;
  final bool isAuthenticated;

  AuthState({
    this.user,
    this.isLoading = false,
    this.errorMessage,
    this.isAuthenticated = false,
  });

  AuthState copyWith({
    UserModel? user,
    bool? isLoading,
    String? errorMessage,
    bool? isAuthenticated,
  }) {
    return AuthState(
      user: user ?? this.user,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final ApiClient _api = ApiClient();

  AuthNotifier() : super(AuthState()) {
    checkInitialAuth();
  }

  Future<void> checkInitialAuth() async {
    final token = await StorageService.getAccessToken();
    final userJson = await StorageService.getUserJson();

    if (token != null && userJson != null) {
      try {
        final user = UserModel.fromJson(jsonDecode(userJson));
        state = state.copyWith(user: user, isAuthenticated: true);
        RealtimeService().connect(token);
        PushNotificationService().registerCurrentTokenWithBackend();
        PushNotificationService().processPendingNavigation();
        await fetchCurrentUser();
      } catch (_) {
        await logout();
      }
    }
  }

  Future<bool> login(String emailOrPhone, String password) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final res = await _api.dio.post('/auth/login', data: {
        'email_or_phone': emailOrPhone.trim(),
        'password': password,
      });

      final accessToken = res.data['access_token'];
      final refreshToken = res.data['refresh_token'];
      final user = UserModel.fromJson(res.data['user']);

      await StorageService.saveTokens(
          accessToken: accessToken, refreshToken: refreshToken);
      await StorageService.saveUserJson(jsonEncode(user.toJson()));

      RealtimeService().connect(accessToken);
      PushNotificationService().registerCurrentTokenWithBackend();

      state = state.copyWith(
          user: user, isAuthenticated: true, isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiClient.extractErrorMessage(
          e,
          'Invalid login credentials. Please check your email/phone and password.',
        ),
      );
      return false;
    }
  }

  Future<bool> signup({
    required String email,
    required String phone,
    required String password,
    required String fullName,
    String city = 'Phagwara',
    String role = 'passenger',
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final res = await _api.dio.post('/auth/register', data: {
        'email': email.trim(),
        'phone': phone.trim(),
        'password': password,
        'full_name': fullName.trim(),
        'city': city,
        'role': role,
      });

      final accessToken = res.data['access_token'];
      final refreshToken = res.data['refresh_token'];
      final user = UserModel.fromJson(res.data['user']);

      await StorageService.saveTokens(
          accessToken: accessToken, refreshToken: refreshToken);
      await StorageService.saveUserJson(jsonEncode(user.toJson()));

      RealtimeService().connect(accessToken);
      PushNotificationService().registerCurrentTokenWithBackend();

      state = state.copyWith(
          user: user, isAuthenticated: true, isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiClient.extractErrorMessage(
          e,
          'Registration failed. This email or phone may already be registered.',
        ),
      );
      return false;
    }
  }

  Future<void> fetchCurrentUser() async {
    try {
      final res = await _api.dio.get('/users/me');
      final user = UserModel.fromJson(res.data);
      await StorageService.saveUserJson(jsonEncode(user.toJson()));
      state = state.copyWith(user: user, isAuthenticated: true);
    } catch (_) {}
  }

  Future<void> switchMode() async {
    try {
      final res = await _api.dio.post('/users/me/switch-mode');
      final newMode = res.data['active_mode'] ?? 'passenger';
      if (state.user != null) {
        final updated = UserModel(
          id: state.user!.id,
          email: state.user!.email,
          phone: state.user!.phone,
          fullName: state.user!.fullName,
          role: state.user!.role,
          isActive: state.user!.isActive,
          isVerified: state.user!.isVerified,
          bio: state.user!.bio,
          city: state.user!.city,
          profilePhotoUrl: state.user!.profilePhotoUrl,
          ratingAverage: state.user!.ratingAverage,
          ratingCount: state.user!.ratingCount,
          activeMode: newMode,
          language: state.user!.language,
          theme: state.user!.theme,
        );
        state = state.copyWith(user: updated);
        await StorageService.saveUserJson(jsonEncode(updated.toJson()));
      }
    } catch (_) {}
  }

  Future<void> updatePreferences({String? theme, String? language}) async {
    if (!state.isAuthenticated) return;
    try {
      final payload = <String, dynamic>{};
      if (theme != null) payload['theme'] = theme;
      if (language != null) payload['language'] = language;
      if (payload.isEmpty) return;
      await _api.dio.put('/users/me/preferences', data: payload);
      await fetchCurrentUser();
    } catch (_) {}
  }

  Future<bool> deactivateAccount() async {
    try {
      await _api.dio.delete('/users/me');
      await logout();
      return true;
    } catch (e) {
      state = state.copyWith(
        errorMessage: ApiClient.extractErrorMessage(
          e,
          'Could not deactivate account right now.',
        ),
      );
      return false;
    }
  }

  Future<void> logout() async {
    await PushNotificationService().unregisterTokenOnLogout();
    RealtimeService().disconnect();
    await StorageService.clearAuth();
    state = AuthState(isAuthenticated: false);
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier();
});
