import '../models/auth_session.dart';
import '../models/rider.dart';

/// Auth boundary. [HttpAuthRepository] (in `http_auth_repository.dart`) is
/// the real implementation, bound in `lib/data/providers.dart`.
abstract class AuthRepository {
  Future<AuthSession> login({
    required String email,
    required String password,
    String? fcmToken,
  });

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  /// Rebuilds a session for an already-authenticated device (e.g. app
  /// relaunch with a valid stored token) via `GET /me`.
  Future<AuthSession> restoreSession({
    required String accessToken,
    required String riderId,
    required bool mustChangePassword,
  });

  /// User-initiated sign-out — calls the real `/logout` endpoint to
  /// invalidate the token server-side. Storage is cleared by the caller
  /// (`AuthController`) afterwards regardless of whether this succeeds.
  Future<void> logout();

  /// Step 1 of the reset-password flow: `POST /forgot-password`.
  Future<void> forgotPassword(String email);

  /// `POST /forgot-password/resend`.
  Future<void> resendForgotPasswordCode(String email);

  /// `POST /forgot-password/verify` — returns the reset token to carry
  /// forward into [resetPassword].
  Future<String> verifyForgotPasswordCode({
    required String email,
    required String code,
  });

  /// `POST /reset-password`.
  Future<void> resetPassword({
    required String email,
    required String resetToken,
    required String password,
    required String passwordConfirmation,
  });

  /// `GET /me` — used to pull-to-refresh the rider profile on demand
  /// (distinct from [restoreSession], which is only run once at bootstrap).
  /// `POST /rider/fcm-token` — registers this device for push.
  Future<void> updateFcmToken(String fcmToken);

  Future<Rider> refreshProfile();

  /// `PUT /profile`. Most profile fields (name/address/vehicle) are
  /// admin-managed and read-only in this app; only the opt-in
  /// notification preferences are rider-editable, but the endpoint expects
  /// the full record, so callers pass a complete updated [Rider].
  Future<Rider> updateProfile(Rider updated);
}

class InvalidCredentialsException implements Exception {
  const InvalidCredentialsException(this.message);
  final String message;
  @override
  String toString() => message;
}

class MockAuthRepository implements AuthRepository {
  @override
  Future<void> updateFcmToken(String fcmToken) async {}

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
    String? fcmToken,
  }) async {
    await Future.delayed(const Duration(milliseconds: 900));

    if (email.trim().isEmpty || password.isEmpty) {
      throw const InvalidCredentialsException('Enter your email and password');
    }

    return AuthSession(
      accessToken: 'mock-token-${DateTime.now().millisecondsSinceEpoch}',
      rider: _mockRider(email.trim()),
      // Password changes are a self-service action from Profile now, not a
      // forced post-login gate — see ChangePasswordScreen.
      mustChangePassword: false,
    );
  }

  @override
  Future<AuthSession> restoreSession({
    required String accessToken,
    required String riderId,
    required bool mustChangePassword,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));
    return AuthSession(
      accessToken: accessToken,
      rider: _mockRider(riderId),
      mustChangePassword: mustChangePassword,
    );
  }

  Rider _mockRider(String username) {
    return Rider(
      id: 'LOG-8821',
      name: 'Daniel Rider',
      username: username,
      phone: '+234 801 234 5678',
      rating: 4.9,
      totalDeliveries: 1240,
      memberSince: DateTime(2021, 10, 12),
      vehicleName: 'Yamaha MT-07',
      vehicleEdition: 'Logistics Special Edition',
      plateNumber: 'RL-8821-EXP',
      insuranceVerified: true,
    );
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await Future.delayed(const Duration(milliseconds: 700));
    if (currentPassword.isEmpty) {
      throw const InvalidCredentialsException('Enter your current password');
    }
  }

  @override
  Future<void> logout() async {
    await Future.delayed(const Duration(milliseconds: 200));
  }

  @override
  Future<void> forgotPassword(String email) async {
    await Future.delayed(const Duration(milliseconds: 700));
  }

  @override
  Future<void> resendForgotPasswordCode(String email) async {
    await Future.delayed(const Duration(milliseconds: 700));
  }

  @override
  Future<String> verifyForgotPasswordCode({
    required String email,
    required String code,
  }) async {
    await Future.delayed(const Duration(milliseconds: 700));
    if (code.trim().length < 4) {
      throw const InvalidCredentialsException('Enter the code we sent you');
    }
    return 'mock-reset-token';
  }

  @override
  Future<void> resetPassword({
    required String email,
    required String resetToken,
    required String password,
    required String passwordConfirmation,
  }) async {
    await Future.delayed(const Duration(milliseconds: 700));
  }

  @override
  Future<Rider> refreshProfile() async {
    await Future.delayed(const Duration(milliseconds: 400));
    return _mockRider('rider@mymore.ng');
  }

  @override
  Future<Rider> updateProfile(Rider updated) async {
    await Future.delayed(const Duration(milliseconds: 500));
    return updated;
  }
}
