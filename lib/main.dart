import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app.dart';
import 'core/push/push_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler);
  final container = ProviderContainer();
  // Push is a nice-to-have: a Firebase failure must never stop the app from
  // starting.
  try {
    await Firebase.initializeApp();
    await container.read(pushServiceProvider).start();
  } catch (_) {}

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const MyMoreRiderApp(),
    ),
  );
}
