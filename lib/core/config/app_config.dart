class AppConfig {
  AppConfig._();

  /// Google Maps reads its key natively (android/local.properties and
  /// ios/Flutter/Secrets.xcconfig, both gitignored). Turn off with
  /// `--dart-define=USE_GOOGLE_MAPS=false` to fall back to the stylized map.
  static const bool useGoogleMaps = bool.fromEnvironment(
    'USE_GOOGLE_MAPS',
    defaultValue: true,
  );

  /// Base URL for the rider REST API. Override at build/run time with:
  ///   flutter run --dart-define=API_BASE_URL=https://api.example.com/api
  /// Every endpoint is requested at `$apiBaseUrl/rider/...`.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.mymoreexpress.com/api',
  );

  /// In-app voice call and chat, backed by the main API's order call endpoint.
  /// Turn off with `--dart-define=IN_APP_CALLS=false`.
  static const bool inAppCallsEnabled = bool.fromEnvironment(
    'IN_APP_CALLS',
    defaultValue: true,
  );

  static const String alatPayServiceUrl = String.fromEnvironment(
    'ALATPAY_SERVICE_URL',
    defaultValue: 'https://mymore-alatpay-production.up.railway.app',
  );

  static const String googleMapsApiKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
    defaultValue: 'AIzaSyDtFN8IsZGwy8bx8ihAqzwKCMR5kkWk124',
  );
}
