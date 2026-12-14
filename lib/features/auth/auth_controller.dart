import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/auth_session.dart';
import '../../core/push/push_token.dart';
import '../../data/providers.dart';

enum AuthStatus { unknown, unauthenticated, authenticated }

class AuthState {
  const AuthState({required this.status, this.session, this.error});

  final AuthStatus status;
  final AuthSession? session;
  final String? error;

  bool get mustChangePassword => session?.mustChangePassword ?? false;

  AuthState copyWith({
    AuthStatus? status,
    AuthSession? session,
    String? error,
  }) {
    return AuthState(
      status: status ?? this.status,
      session: session ?? this.session,
      error: error,
    );
  }
}

class AuthController extends StateNotifier<AuthState> {
  AuthController(this._ref)
    : super(const AuthState(status: AuthStatus.unknown)) {
    _bootstrap();
  }

  final Ref _ref;

  Future<void> _bootstrap() async {
    try {
      final storage = _ref.read(secureStorageProvider);
      final token = await storage.readAccessToken();
      final riderId = await storage.readRiderId();
      if (token == null || riderId == null) {
        state = const AuthState(status: AuthStatus.unauthenticated);
        return;
      }
      final mustChangePassword = await storage.readMustChangePassword();
      final session = await _ref
          .read(authRepositoryProvider)
          .restoreSession(
            accessToken: token,
            riderId: riderId,
            mustChangePassword: mustChangePassword,
          );
      state = AuthState(status: AuthStatus.authenticated, session: session);
    } catch (_) {
      // A broken/unavailable secure-storage read (e.g. a fresh simulator's
      // keychain) or an unreachable backend on relaunch must never strand
      // the app on the splash screen forever.
      state = const AuthState(status: AuthStatus.unauthenticated);
    }
  }

  Future<bool> login({required String email, required String password}) async {
    state = state.copyWith(error: null);
    try {
      final session = await _ref
          .read(authRepositoryProvider)
          .login(
            email: email,
            password: password,
            fcmToken: _ref.read(pushTokenProvider),
          );
      // Token is written to secure storage only here, on a successful login.
      await _ref
          .read(secureStorageProvider)
          .saveSession(
            accessToken: session.accessToken,
            riderId: session.rider.id,
            mustChangePassword: session.mustChangePassword,
          );
      state = AuthState(status: AuthStatus.authenticated, session: session);
      return true;
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        error: e.toString(),
      );
      return false;
    }
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final session = state.session;
    if (session == null) return false;
    try {
      await _ref
          .read(authRepositoryProvider)
          .changePassword(
            currentPassword: currentPassword,
            newPassword: newPassword,
          );
      await _ref.read(secureStorageProvider).setMustChangePassword(false);
      state = state.copyWith(
        status: AuthStatus.authenticated,
        session: session.copyWith(mustChangePassword: false),
      );
      return true;
    } catch (e) {
      // UnimplementedError carries a clean, user-facing message (there is
      // no documented change-password endpoint yet) — surface it verbatim
      // instead of the default "Instance of 'UnimplementedError'" text.
      final message = e is UnimplementedError
          ? (e.message?.toString() ?? e.toString())
          : e.toString();
      state = state.copyWith(error: message);
      return false;
    }
  }

  Future<bool> forgotPassword(String email) async {
    state = state.copyWith(error: null);
    try {
      await _ref.read(authRepositoryProvider).forgotPassword(email);
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }

  Future<bool> resendForgotPasswordCode(String email) async {
    state = state.copyWith(error: null);
    try {
      await _ref.read(authRepositoryProvider).resendForgotPasswordCode(email);
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }

  Future<String?> verifyForgotPasswordCode({
    required String email,
    required String code,
  }) async {
    state = state.copyWith(error: null);
    try {
      return await _ref
          .read(authRepositoryProvider)
          .verifyForgotPasswordCode(email: email, code: code);
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return null;
    }
  }

  Future<bool> resetPassword({
    required String email,
    required String resetToken,
    required String password,
    required String passwordConfirmation,
  }) async {
    state = state.copyWith(error: null);
    try {
      await _ref
          .read(authRepositoryProvider)
          .resetPassword(
            email: email,
            resetToken: resetToken,
            password: password,
            passwordConfirmation: passwordConfirmation,
          );
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }

  /// Pull-to-refresh for the rider profile (`GET /me`), independent of the
  /// once-at-bootstrap [restoreSession] call.
  Future<void> refreshProfile() async {
    final session = state.session;
    if (session == null) return;
    try {
      final rider = await _ref.read(authRepositoryProvider).refreshProfile();
      state = state.copyWith(
        session: AuthSession(
          accessToken: session.accessToken,
          rider: rider,
          mustChangePassword: session.mustChangePassword,
        ),
      );
    } catch (_) {
      // Keep showing the last-known profile on a failed refresh.
    }
  }

  Future<bool> updateNotificationPreferences({
    bool? whatsappOptIn,
    bool? emailOptIn,
    bool? pushOptIn,
  }) async {
    final session = state.session;
    if (session == null) return false;
    final updatedRider = session.rider.copyWith(
      whatsappOptIn: whatsappOptIn,
      emailOptIn: emailOptIn,
      pushOptIn: pushOptIn,
    );
    try {
      final rider = await _ref
          .read(authRepositoryProvider)
          .updateProfile(updatedRider);
      state = state.copyWith(
        session: AuthSession(
          accessToken: session.accessToken,
          rider: rider,
          mustChangePassword: session.mustChangePassword,
        ),
      );
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }

  /// User-initiated sign-out: calls the real `/logout` endpoint to
  /// invalidate the token server-side first (best-effort — the local
  /// session is cleared either way), then clears storage.
  Future<void> logout() async {
    try {
      await _ref.read(authRepositoryProvider).logout();
    } catch (_) {
      // Ignore — we're clearing the local session regardless.
    }
    await _ref.read(secureStorageProvider).clear();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  /// 401-triggered forced sign-out: the token is already dead server-side,
  /// so this skips the `/logout` call and just clears local state.
  Future<void> forceLogout() async {
    await _ref.read(secureStorageProvider).clear();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}

final authControllerProvider = StateNotifierProvider<AuthController, AuthState>(
  (ref) {
    return AuthController(ref);
  },
);
