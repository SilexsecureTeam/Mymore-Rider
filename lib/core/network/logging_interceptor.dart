import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Debug-only request/response logger. Deep-redacts any header/body key
/// that matches (case-insensitively) a credential-shaped field before it
/// ever reaches `debugPrint`.
///
/// Only ever instantiate this behind `if (kDebugMode)` — never
/// unconditionally, even though the redaction itself is defense-in-depth
/// regardless of build mode.
class RedactedLoggingInterceptor extends Interceptor {
  static const _sensitiveKeys = {
    'authorization',
    'password',
    'password_confirmation',
    'token',
    'access_token',
    'reset_token',
    'fcm_token',
    'code',
  };

  static const _redacted = '***redacted***';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    debugPrint(
      '--> ${options.method} ${options.uri}\n'
      'headers: ${_redact(options.headers)}\n'
      'body: ${_redact(options.data)}',
    );
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    debugPrint(
      '<-- ${response.statusCode} ${response.requestOptions.uri}\n'
      'body: ${_redact(response.data)}',
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    debugPrint(
      '<-- ERROR ${err.response?.statusCode} ${err.requestOptions.uri}\n'
      'body: ${_redact(err.response?.data)}\n'
      'message: ${err.message}',
    );
    handler.next(err);
  }

  dynamic _redact(dynamic value) {
    if (value is Map) {
      return value.map((key, v) {
        final isSensitive = _sensitiveKeys.contains(
          key.toString().toLowerCase(),
        );
        return MapEntry(key, isSensitive ? _redacted : _redact(v));
      });
    }
    if (value is List) {
      return value.map(_redact).toList();
    }
    return value;
  }
}
