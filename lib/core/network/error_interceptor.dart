import 'package:dio/dio.dart';
import 'api_exception.dart';

/// Maps every [DioException] into the typed [ApiException] hierarchy so
/// repositories/controllers never have to inspect Dio internals. On a 401,
/// [onUnauthorized] runs first (clearing the dead session) before the
/// rejection propagates.
class ErrorInterceptor extends Interceptor {
  ErrorInterceptor({required this.onUnauthorized});

  final Future<void> Function() onUnauthorized;

  // Endpoints that are never called with a bearer token in the first place —
  // a 401 here means "bad credentials/code", never "your session expired".
  static const _publicAuthPathSuffixes = [
    '/login',
    '/forgot-password',
    '/forgot-password/resend',
    '/forgot-password/verify',
    '/reset-password',
  ];

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final statusCode = err.response?.statusCode;

    if (statusCode == 401) {
      final path = err.requestOptions.path;
      final isPublicAuthCall = _publicAuthPathSuffixes.any(
        (s) => path.endsWith(s),
      );
      final data = err.response?.data;
      final backendMessage = (data is Map && data['message'] is String)
          ? data['message'] as String
          : null;

      if (isPublicAuthCall) {
        // No session existed to expire — this is just a rejected login/reset
        // attempt. Don't force-logout, and show the real reason.
        handler.reject(
          _wrap(
            err,
            UnauthorizedException(backendMessage ?? 'Invalid credentials.'),
          ),
        );
        return;
      }

      await onUnauthorized();
      handler.reject(
        _wrap(
          err,
          UnauthorizedException(
            backendMessage ?? 'Your session has expired. Please log in again.',
          ),
        ),
      );
      return;
    }

    switch (err.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
      case DioExceptionType.connectionError:
        handler.reject(_wrap(err, const NetworkException()));
        return;
      case DioExceptionType.cancel:
      case DioExceptionType.badCertificate:
      case DioExceptionType.unknown:
        if (err.error is ApiException) {
          handler.next(err);
          return;
        }
        handler.reject(_wrap(err, const NetworkException()));
        return;
      case DioExceptionType.badResponse:
        break;
    }

    if (statusCode == 422) {
      final data = err.response?.data;
      final fieldErrors = <String, List<String>>{};
      String message = 'Please check the highlighted fields and try again.';
      if (data is Map) {
        final errors = data['errors'];
        if (errors is Map) {
          errors.forEach((key, value) {
            if (value is List) {
              fieldErrors[key.toString()] = value
                  .map((e) => e.toString())
                  .toList();
            } else if (value != null) {
              fieldErrors[key.toString()] = [value.toString()];
            }
          });
        }
        final topMessage = data['message'];
        if (topMessage is String && topMessage.isNotEmpty) message = topMessage;
      }
      handler.reject(_wrap(err, ValidationException(message, fieldErrors)));
      return;
    }

    if (statusCode != null && statusCode >= 500) {
      handler.reject(
        _wrap(
          err,
          ServerException(
            'Server error ($statusCode). Please try again shortly.',
            statusCode,
          ),
        ),
      );
      return;
    }

    if (statusCode != null) {
      String message = 'Request failed ($statusCode).';
      final data = err.response?.data;
      if (data is Map &&
          data['message'] is String &&
          (data['message'] as String).isNotEmpty) {
        message = data['message'] as String;
      }
      handler.reject(_wrap(err, ServerException(message, statusCode)));
      return;
    }

    handler.reject(_wrap(err, const UnknownApiException()));
  }

  DioException _wrap(DioException original, ApiException exception) {
    return DioException(
      requestOptions: original.requestOptions,
      response: original.response,
      type: original.type,
      error: exception,
      message: exception.message,
    );
  }
}
