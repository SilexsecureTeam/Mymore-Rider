import 'rider.dart';

class AuthSession {
  const AuthSession({
    required this.accessToken,
    required this.rider,
    required this.mustChangePassword,
  });

  final String accessToken;
  final Rider rider;
  final bool mustChangePassword;

  AuthSession copyWith({bool? mustChangePassword}) {
    return AuthSession(
      accessToken: accessToken,
      rider: rider,
      mustChangePassword: mustChangePassword ?? this.mustChangePassword,
    );
  }
}
