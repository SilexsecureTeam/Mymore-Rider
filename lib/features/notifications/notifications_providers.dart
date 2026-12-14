import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/notification_item.dart';
import '../../data/providers.dart';

final notificationsProvider =
    FutureProvider.autoDispose<List<NotificationItem>>((ref) {
      return ref.read(notificationRepositoryProvider).list();
    });

final unreadNotificationCountProvider = FutureProvider.autoDispose<int>((ref) {
  return ref.read(notificationRepositoryProvider).unreadCount();
});
