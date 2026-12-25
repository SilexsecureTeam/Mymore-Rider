import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Single point of contact for anything that must never live in plaintext
/// prefs/logs: auth tokens and session flags. Backed by Keychain on iOS and
/// EncryptedSharedPreferences on Android.
class SecureStorageService {
  SecureStorageService()
    : _storage = const FlutterSecureStorage(
        aOptions: AndroidOptions(encryptedSharedPreferences: true),
        iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
      );

  final FlutterSecureStorage _storage;

  static const _kAccessToken = 'auth_access_token';
  static const _kRiderId = 'auth_rider_id';
  static const _kMustChangePassword = 'auth_must_change_password';

  Future<void> saveSession({
    required String accessToken,
    required String riderId,
    required bool mustChangePassword,
  }) async {
    await Future.wait([
      _storage.write(key: _kAccessToken, value: accessToken),
      _storage.write(key: _kRiderId, value: riderId),
      _storage.write(
        key: _kMustChangePassword,
        value: mustChangePassword.toString(),
      ),
    ]);
  }

  Future<void> setMustChangePassword(bool value) async {
    await _storage.write(key: _kMustChangePassword, value: value.toString());
  }

  Future<String?> readAccessToken() => _storage.read(key: _kAccessToken);

  Future<String?> readRiderId() => _storage.read(key: _kRiderId);

  Future<bool> readMustChangePassword() async {
    final raw = await _storage.read(key: _kMustChangePassword);
    return raw == 'true';
  }

  Future<bool> hasSession() async => (await readAccessToken()) != null;

  Future<void> clear() => _storage.deleteAll();
}
