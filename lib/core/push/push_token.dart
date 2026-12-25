import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The device's push token, sent with sign-in so the backend can reach this
/// device. Null until Firebase Messaging is configured and hands one over.
final pushTokenProvider = StateProvider<String?>((ref) => null);
