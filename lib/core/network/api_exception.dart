/// Typed error hierarchy every repository throws instead of leaking raw
/// [DioException]s up into controllers/screens.
sealed class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// No usable connection to the API (timeout, DNS failure, offline device).
class NetworkException extends ApiException {
  const NetworkException([
    super.message = 'Could not reach the server. Check your connection.',
  ]);
}

/// HTTP 401 — the bearer token is missing/expired/revoked.
class UnauthorizedException extends ApiException {
  const UnauthorizedException([
    super.message = 'Your session has expired. Please log in again.',
  ]);
}

/// HTTP 422 — field-level validation errors from the backend.
class ValidationException extends ApiException {
  const ValidationException(super.message, this.fieldErrors);

  final Map<String, List<String>> fieldErrors;
}

/// HTTP 5xx (or any other non-2xx not covered above).
class ServerException extends ApiException {
  const ServerException(super.message, this.statusCode);

  final int statusCode;
}

/// Anything else — malformed response, unexpected shape, etc.
class UnknownApiException extends ApiException {
  const UnknownApiException([
    super.message = 'Something went wrong. Please try again.',
  ]);
}
