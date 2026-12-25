import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/providers.dart';
import '../../features/auth/auth_controller.dart';
import '../../features/orders/delivery_flow_controller.dart';
import '../router/app_router.dart';
import 'order_links.dart';
import 'push_token.dart';

const _channel = AndroidNotificationChannel(
  'order_updates_sound_v2',
  'Order updates',
  description: 'New jobs, assignments and delivery updates.',
  importance: Importance.high,
  playSound: true,
);

/// Separate from [_channel] so an incoming call/message can't be muted by
/// turning down ordinary order-update notifications, or vice versa.
const _callsChannel = AndroidNotificationChannel(
  'calls',
  'Calls & messages',
  description: 'Incoming calls and messages from your customer.',
  importance: Importance.max,
  playSound: true,
);

/// Runs in a separate isolate while the app is backgrounded or killed. The
/// OS only auto-displays messages with a `notification` block; the backend
/// sends title/message in `data`, so without this those never show at all.
@pragma('vm:entry-point')
Future<void> firebaseBackgroundHandler(RemoteMessage message) async {
  if (message.notification != null) return;
  final title = message.data['title']?.toString();
  final body =
      message.data['message']?.toString() ?? message.data['body']?.toString();
  if (title == null && body == null) return;

  await Firebase.initializeApp();
  final local = FlutterLocalNotificationsPlugin();
  await local.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    ),
  );
  final android = local
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  await android?.createNotificationChannel(_channel);
  await android?.createNotificationChannel(_callsChannel);

  final isCallOrChat = const {
    'incoming_call',
    'chat_message',
  }.contains(message.data['type']?.toString());
  final channel = isCallOrChat ? _callsChannel : _channel;
  await local.show(
    id: message.messageId?.hashCode ?? message.hashCode,
    title: title,
    body: body,
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        channel.id,
        channel.name,
        channelDescription: channel.description,
        importance: channel.importance,
        priority: Priority.high,
        playSound: true,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
      ),
    ),
    payload: jsonEncode(message.data),
  );
}

/// Registers the device for push, shows messages that arrive while the app
/// is open (Android drops those otherwise), and turns a tap into the right
/// screen for that order.
class PushService {
  PushService(this._ref);

  final Ref _ref;
  final _local = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  final Set<String> _announced = {};

  Future<void> start() async {
    final messaging = FirebaseMessaging.instance;

    final settings = await messaging.requestPermission();
    if (settings.authorizationStatus == AuthorizationStatus.denied) return;

    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
      onDidReceiveNotificationResponse: (response) =>
          _openPayload(response.payload),
    );
    final androidPlugin = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidPlugin?.createNotificationChannel(_channel);
    await androidPlugin?.createNotificationChannel(_callsChannel);

    await messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    _ready = true;
    FirebaseMessaging.onMessage.listen(_showWhileOpen);
    FirebaseMessaging.onMessageOpenedApp.listen((m) => _open(m.data));

    final launchedFrom = await messaging.getInitialMessage();
    if (launchedFrom != null) _open(launchedFrom.data);

    final launchDetails = await _local.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp ?? false) {
      _openPayload(launchDetails!.notificationResponse?.payload);
    }

    final token = await messaging.getToken();
    if (token != null) await _publish(token);
    messaging.onTokenRefresh.listen(_publish);
  }

  Future<void> announceBooking(String orderId) async {
    if (!_ready || !_announced.add(orderId)) return;
    await _local.show(
      id: orderId.hashCode,
      title: 'New booking',
      body: 'Order #$orderId is ready to review.',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          importance: Importance.high,
          priority: Priority.high,
          playSound: true,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
        ),
      ),
      payload: jsonEncode({'order_id': orderId, 'status': 'assigned'}),
    );
  }

  void _showWhileOpen(RemoteMessage message) {
    final orderId = message.data['order_id']?.toString();
    if (orderId != null) _announced.add(orderId);
    if (_ref.read(authControllerProvider).session != null) {
      _ref
          .read(deliveryFlowControllerProvider.notifier)
          .openFromNotification(message.data['status']?.toString());
    }
    if (!Platform.isAndroid) return;
    final notification = message.notification;
    final title = notification?.title ?? message.data['title']?.toString();
    final body = notification?.body ?? message.data['message']?.toString();
    if (title == null && body == null) return;

    final isCallOrChat = const {
      'incoming_call',
      'chat_message',
    }.contains(message.data['type']?.toString());
    final channel = isCallOrChat ? _callsChannel : _channel;

    _local.show(
      id: message.hashCode,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          importance: channel.importance,
          priority: Priority.high,
          playSound: true,
        ),
      ),
      payload: jsonEncode(message.data),
    );
  }

  void _openPayload(String? payload) {
    if (payload == null || payload.isEmpty) return;
    try {
      _open(Map<String, dynamic>.from(jsonDecode(payload) as Map));
    } catch (_) {}
  }

  /// Navigates now if signed in; otherwise parks the link for the shell to
  /// open once sign-in finishes.
  void _open(Map<String, dynamic> data) {
    final link = (
      orderId: data['order_id']?.toString(),
      status: data['status']?.toString(),
      type: data['type']?.toString(),
    );
    if (_ref.read(authControllerProvider).session == null) {
      _ref.read(pendingOrderLinkProvider.notifier).state = link;
      return;
    }
    openResolvedLink(
      router: _ref.read(appRouterProvider),
      orders: _ref.read(orderRepositoryProvider),
      flow: _ref.read(deliveryFlowControllerProvider.notifier),
      link: link,
    );
  }

  Future<void> _publish(String token) async {
    _ref.read(pushTokenProvider.notifier).state = token;
    try {
      await _ref.read(authRepositoryProvider).updateFcmToken(token);
    } catch (_) {}
  }
}

final pushServiceProvider = Provider<PushService>((ref) => PushService(ref));
