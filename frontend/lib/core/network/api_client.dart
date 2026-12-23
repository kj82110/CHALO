import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:chalo/core/storage/storage_service.dart';

class ApiClient {
  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;

  static const String _envApiBaseUrl =
      String.fromEnvironment('API_BASE_URL', defaultValue: '');

  late Dio dio;
  String _baseUrl = 'http://127.0.0.1:8000/api';

  String get baseUrl => _baseUrl;

  ApiClient._internal() {
    _initializeBaseUrl();
    dio = Dio(
      BaseOptions(
        baseUrl: _baseUrl,
        connectTimeout: const Duration(seconds: 45),
        receiveTimeout: const Duration(seconds: 45),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await StorageService.getAccessToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (DioException error, handler) {
          debugPrint(
              '[API ERROR] ${error.requestOptions.path}: ${error.response?.statusCode} - ${error.message}');
          return handler.next(error);
        },
      ),
    );
  }

  void _initializeBaseUrl() {
    if (_envApiBaseUrl.isNotEmpty) {
      _baseUrl = normalizeApiUrl(_envApiBaseUrl);
      return;
    }

    if (kIsWeb) {
      final appUri = Uri.base;
      _baseUrl = Uri(
        scheme: appUri.scheme,
        host: appUri.host,
        port: 8000,
        path: '/api',
      ).toString();
    } else {
      // Uses 127.0.0.1:8000 for physical Android USB debugging via `adb reverse tcp:8000 tcp:8000`
      // and Windows desktop; emulator users can switch to http://10.0.2.2:8000/api in settings.
      _baseUrl = 'http://127.0.0.1:8000/api';
    }
  }

  static String normalizeApiUrl(String rawUrl) {
    var trimmed = rawUrl.replaceAll(RegExp(r'\s+'), '');
    if (trimmed.isEmpty) return 'http://127.0.0.1:8000/api';
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      final isCloudHost = trimmed.contains('.onrender.com') ||
          trimmed.contains('.railway.app') ||
          trimmed.contains('.koyeb.app') ||
          trimmed.contains('.fly.dev');
      trimmed = '${isCloudHost ? 'https' : 'http'}://$trimmed';
    } else if (trimmed.startsWith('http://') &&
        (trimmed.contains('.onrender.com') ||
            trimmed.contains('.railway.app') ||
            trimmed.contains('.koyeb.app') ||
            trimmed.contains('.fly.dev'))) {
      trimmed = 'https://${trimmed.substring(7)}';
    }
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    if (!trimmed.endsWith('/api')) {
      trimmed = '$trimmed/api';
    }
    final parsed = Uri.tryParse(trimmed);
    if (parsed == null || parsed.host.isEmpty) {
      return 'http://127.0.0.1:8000/api';
    }
    return trimmed;
  }

  Future<void> loadSavedBaseUrl() async {
    final saved = await StorageService.getApiBaseUrl();
    if (saved != null && saved.trim().isNotEmpty) {
      final normalized = normalizeApiUrl(saved);
      await setCustomBaseUrl(normalized, persist: normalized != saved);
    }
  }

  Future<void> setCustomBaseUrl(String newUrl, {bool persist = true}) async {
    final normalized = normalizeApiUrl(newUrl);
    _baseUrl = normalized;
    dio.options.baseUrl = normalized;
    if (persist) {
      await StorageService.saveApiBaseUrl(normalized);
    }
  }

  Future<void> resetBaseUrl() async {
    await StorageService.clearApiBaseUrl();
    _initializeBaseUrl();
    dio.options.baseUrl = _baseUrl;
  }

  Future<bool> testHealth() async {
    try {
      final rootUrl = _baseUrl.endsWith('/api')
          ? _baseUrl.substring(0, _baseUrl.length - 4)
          : _baseUrl;
      final res = await Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 45),
          receiveTimeout: const Duration(seconds: 45),
        ),
      ).get('$rootUrl/health');
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static String extractErrorMessage(Object error, String fallback) {
    if (error is DioException) {
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.receiveTimeout ||
          (error.type == DioExceptionType.unknown && error.response == null)) {
        return 'Cannot reach CHALO backend (${ApiClient().baseUrl}). Check your internet connection or Server URL.';
      }
      final data = error.response?.data;
      if (data is Map && data['detail'] != null) {
        final detail = data['detail'];
        if (detail is String) return detail;
        if (detail is List && detail.isNotEmpty) {
          final first = detail.first;
          if (first is Map && first['msg'] != null) {
            return first['msg'].toString();
          }
        }
      }
    }
    return fallback;
  }
}
