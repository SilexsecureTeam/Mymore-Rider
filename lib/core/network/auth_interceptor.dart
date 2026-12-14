import 'package:dio/dio.dart';

/// Attaches the bearer token (read fresh from secure storage on every
/// request — never cached in memory here) and forces `Content-Type:
/// application/json` on every non-GET request.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({required this.readToken});

  final Future<String?> Function() readToken;

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await readToken();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    if (options.method.toUpperCase() != 'GET') {
      options.headers['Content-Type'] = 'application/json';
    }
    handler.next(options);
  }
}
