import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:chalo/core/storage/storage_service.dart';

class ApiClient {
  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;

  late Dio dio;
  String _baseUrl = "http://127.0.0.1:8000/api";

  String get baseUrl => _baseUrl;

  ApiClient._internal() {
    _initializeBaseUrl();
    dio = Dio(
      BaseOptions(
        baseUrl: _baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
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
          debugPrint("[API ERROR] ${error.requestOptions.path}: ${error.response?.statusCode} - ${error.message}");
          return handler.next(error);
        },
      ),
    );
  }

  void _initializeBaseUrl() {
    if (kIsWeb) {
      _baseUrl = "http://localhost:8000/api";
    } else {
      // Default Android Emulator or fallback
      _baseUrl = "http://10.0.2.2:8000/api";
    }
  }

  void setCustomBaseUrl(String newUrl) {
    _baseUrl = newUrl;
    dio.options.baseUrl = newUrl;
  }
}
