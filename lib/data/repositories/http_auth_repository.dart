import 'package:dio/dio.dart';
import '../../core/network/api_exception.dart';
import '../../core/utils/json_map_extensions.dart';
import '../models/auth_session.dart';
import '../models/rider.dart';
import 'auth_repository.dart';

/// HTTP-backed [AuthRepository]. Every endpoint below is scoped under
/// `/rider/...` per the live Postman collection. Only `login`'s
/// `data.token` field is confirmed — every other response shape (including
/// `/me`'s rider fields) is a best-effort guess, parsed defensively via
/// [Rider.fromJson].
class HttpAuthRepository implements AuthRepository {
  HttpAuthRepository(this._dio);

  final Dio _dio;

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
    String? fcmToken,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/rider/login',
      data: {'email': email, 'password': password, 'fcm_token': ?fcmToken},
    );
    final data = unwrapData(response.data ?? const {});
    final token = data.stringOrNull('token');
    if (token == null || token.isEmpty) {
      throw const UnknownApiException(
        'Login succeeded but no access token was returned.',
      );
    }

    // The login response's rider/user object shape (if any) isn't
    // confirmed, so `/me` — fetched with the freshly-issued token, since
    // it hasn't been persisted to secure storage yet — is the single
    // source of truth for building the session.
    final meResponse = await _dio.get<Map<String, dynamic>>(
      '/rider/me',
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
    final rider = Rider.fromJson(meResponse.data ?? const {});

    return AuthSession(
      accessToken: token,
      rider: rider,
      // No documented field indicates a forced password change; that flow
      // is now self-service from Profile, not a post-login gate.
      mustChangePassword: false,
    );
  }

  @override
  Future<AuthSession> restoreSession({
    required String accessToken,
    required String riderId,
    required bool mustChangePassword,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>('/rider/me');
    final rider = Rider.fromJson(response.data ?? const {});
    return AuthSession(
      accessToken: accessToken,
      rider: rider,
      mustChangePassword: mustChangePassword,
    );
  }

  @override
  Future<void> logout() async {
    // An empty POST body is rejected with a 403 by the edge/WAF in front of
    // the API before it ever reaches Laravel — always send `{}` explicitly.
    await _dio.post('/rider/logout', data: <String, dynamic>{});
  }

  // No documented change-password endpoint exists in the API contract —
  // deliberately not guessed. `ChangePasswordScreen` catches this and shows
  // a "not available yet" state instead of crashing.
  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) {
    throw UnimplementedError(
      'Change password endpoint not yet available — pending backend confirmation',
    );
  }

  @override
  Future<void> forgotPassword(String email) async {
    await _dio.post('/rider/forgot-password', data: {'email': email});
  }

  @override
  Future<void> resendForgotPasswordCode(String email) async {
    await _dio.post('/rider/forgot-password/resend', data: {'email': email});
  }

  @override
  Future<String> verifyForgotPasswordCode({
    required String email,
    required String code,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/rider/forgot-password/verify',
      data: {'email': email, 'code': code},
    );
    final data = unwrapData(response.data ?? const {});
    final resetToken = data.stringOrNull('reset_token');
    if (resetToken == null || resetToken.isEmpty) {
      throw const UnknownApiException(
        'Verification succeeded but no reset token was returned.',
      );
    }
    return resetToken;
  }

  @override
  Future<void> resetPassword({
    required String email,
    required String resetToken,
    required String password,
    required String passwordConfirmation,
  }) async {
    await _dio.post(
      '/rider/reset-password',
      data: {
        'email': email,
        'reset_token': resetToken,
        'password': password,
        'password_confirmation': passwordConfirmation,
      },
    );
  }

  @override
  Future<void> updateFcmToken(String fcmToken) async {
    await _dio.post('/rider/fcm-token', data: {'fcm_token': fcmToken});
  }

  @override
  Future<Rider> refreshProfile() async {
    final response = await _dio.get<Map<String, dynamic>>('/rider/me');
    return Rider.fromJson(response.data ?? const {});
  }

  @override
  Future<Rider> updateProfile(Rider updated) async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/rider/profile',
      data: {
        'name': updated.name,
        'address': updated.address,
        'vehicle_type': updated.vehicleName,
        'vehicle_registration': updated.plateNumber,
        'whatsapp_number': updated.whatsappNumber,
        'whatsapp_opt_in': updated.whatsappOptIn,
        'email_opt_in': updated.emailOptIn,
        'push_opt_in': updated.pushOptIn,
      },
    );
    final body = response.data;
    if (body == null || body.isEmpty) return updated;
    return Rider.fromJson(body);
  }
}
