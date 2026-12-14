# MyMore Xpress — Rider App

Flutter rider app: login/security, live order dispatch, pickup/package verification,
cash & transfer payment collection, wallet, profile, and in-app messaging.

## Architecture

- **State management**: Riverpod (`flutter_riverpod`).
- **Navigation**: `go_router`, with a `StatefulShellRoute` for the Home/Wallet/Profile
  bottom tabs and redirect guards enforcing the auth flow.
- **Backend**: not wired up yet. All networking goes through repository interfaces in
  `lib/data/repositories/` (`AuthRepository`, `OrderRepository`, `WalletRepository`,
  `MessageRepository`), each currently bound to a `Mock*` implementation in
  `lib/data/providers.dart`. To integrate a real API, write an HTTP-backed
  implementation of each interface (e.g. using `dio`) and swap the binding in that one
  file — no screen or controller code needs to change.

## Security notes

- Auth tokens and the "must change password" flag are stored via
  `flutter_secure_storage` (`lib/core/security/secure_storage_service.dart`) — Keychain
  on iOS, EncryptedSharedPreferences on Android. Never store credentials in
  `SharedPreferences` or logs.
- Password fields are obscured with a show/hide toggle and autocorrect/suggestions
  disabled; new passwords are validated client-side for length/number/symbol
  (`lib/core/utils/validators.dart`).
- `go_router` redirects unauthenticated users to Login and force-routes any rider with
  `mustChangePassword` to Change Password before they can reach the rest of the app.
- No secrets are committed. Google Maps keys are wired as native placeholders — see
  below — never hardcode a key in Dart source.
- When integrating the real API, attach the bearer token via an HTTP client
  interceptor and require HTTPS; avoid proxying the Google Directions API key through
  the client — route real turn-by-turn requests through the backend instead.

## Maps

The app ships pointed at real OpenStreetMap tiles via `flutter_map`
(`lib/core/widgets/osm_map_view.dart`) — no API key or billing account required, so
maps render immediately on every platform.

### Switching to Google Maps later

`lib/core/widgets/map_canvas.dart` already has a Google Maps code path
(`lib/core/widgets/live_map_view.dart`) wired up and ready — it's just off by default.
To switch to it:

1. Create a billing-enabled Google Cloud project and a Maps SDK key for Android and
   iOS, each restricted to your app's package name / bundle ID.
2. Replace `YOUR_GOOGLE_MAPS_API_KEY_HERE` in
   `android/app/src/main/AndroidManifest.xml` (the `com.google.android.geo.API_KEY`
   meta-data) and in `ios/Runner/AppDelegate.swift` (`GMSServices.provideAPIKey`).
   Do not commit real keys — prefer injecting them via local, gitignored config or CI
   secrets.
3. Run with the flag on:
   ```
   flutter run --dart-define=USE_GOOGLE_MAPS=true
   ```

## Getting started

```
flutter pub get
flutter run
```
