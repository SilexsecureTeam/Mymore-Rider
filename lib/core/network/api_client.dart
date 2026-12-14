import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'auth_interceptor.dart';
import 'error_interceptor.dart';
import 'logging_interceptor.dart';

/// Builds the single shared [Dio] instance used by every HTTP repository.
/// [readToken] is called fresh on every request (never cached here) and
/// [onUnauthorized] runs once, before any 401 response is surfaced to the
/// caller, so the dead session can be cleared without an extra round trip.
Dio buildApiClient({
  required String baseUrl,
  required Future<String?> Function() readToken,
  required Future<void> Function() onUnauthorized,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 15),
      headers: const {'Accept': 'application/json'},
    ),
  );

  dio.interceptors.addAll([
    AuthInterceptor(readToken: readToken),
    // Logger must come before ErrorInterceptor: it rejects errors, which
    // stops later interceptors' onError from running, so failures (422,
    // timeouts, network) would otherwise never be logged.
    if (kDebugMode) RedactedLoggingInterceptor(),
    ErrorInterceptor(onUnauthorized: onUnauthorized),
  ]);

  return dio;
}
