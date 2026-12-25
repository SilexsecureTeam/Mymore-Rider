import '../models/notification_item.dart';

/// Notification boundary. [HttpNotificationRepository] (in
/// `http_notification_repository.dart`) is the real implementation, bound
/// in `lib/data/providers.dart`.
abstract class NotificationRepository {
  /// `GET /notifications`.
  Future<List<NotificationItem>> list();

  /// `GET /notifications/unread-count`.
  Future<int> unreadCount();

  /// `POST /notifications/{id}/read`.
  Future<void> markRead(String id);

  /// `POST /notifications/read-all`.
  Future<void> markAllRead();
}

class MockNotificationRepository implements NotificationRepository {
  final List<NotificationItem> _items = [
    NotificationItem(
      id: '1',
      title: 'New Delivery',
      body: '1042 Market St, Suite 200 — Confirm Cash Payment',
      createdAt: DateTime.now().subtract(const Duration(hours: 2)),
      read: false,
    ),
  ];

  @override
  Future<List<NotificationItem>> list() async {
    await Future.delayed(const Duration(milliseconds: 400));
    return List.unmodifiable(_items);
  }

  @override
  Future<int> unreadCount() async {
    await Future.delayed(const Duration(milliseconds: 200));
    return _items.where((n) => !n.read).length;
  }

  @override
  Future<void> markRead(String id) async {
    await Future.delayed(const Duration(milliseconds: 200));
    final index = _items.indexWhere((n) => n.id == id);
    if (index != -1) {
      _items[index] = NotificationItem(
        id: _items[index].id,
        title: _items[index].title,
        body: _items[index].body,
        createdAt: _items[index].createdAt,
        read: true,
      );
    }
  }

  @override
  Future<void> markAllRead() async {
    await Future.delayed(const Duration(milliseconds: 200));
    for (var i = 0; i < _items.length; i++) {
      _items[i] = NotificationItem(
        id: _items[i].id,
        title: _items[i].title,
        body: _items[i].body,
        createdAt: _items[i].createdAt,
        read: true,
      );
    }
  }
}
