import 'package:dio/dio.dart';
import '../models/notification_item.dart';
import 'notification_repository.dart';

/// HTTP-backed [NotificationRepository]. Endpoints are scoped under
/// `/rider/...` per the live Postman collection.
class HttpNotificationRepository implements NotificationRepository {
  HttpNotificationRepository(this._dio);

  final Dio _dio;

  @override
  Future<List<NotificationItem>> list() async {
    final response = await _dio.get('/rider/notifications');
    return _extractList(response.data).map(NotificationItem.fromJson).toList();
  }

  @override
  Future<int> unreadCount() async {
    final response = await _dio.get('/rider/notifications/unread-count');
    final body = response.data;
    if (body is Map) {
      final data = body['data'] is Map ? body['data'] as Map : body;
      final value =
          data['unread_count'] ?? data['count'] ?? data['unreadCount'];
      if (value is num) return value.toInt();
      if (value is String) return int.tryParse(value) ?? 0;
    }
    if (body is num) return body.toInt();
    return 0;
  }

  // A zero-length POST body is rejected with a 403 by the edge/WAF in
  // front of the API before it ever reaches Laravel — always send `{}`
  // explicitly on bodyless action endpoints.
  @override
  Future<void> markRead(String id) async {
    await _dio.post('/rider/notifications/$id/read', data: <String, dynamic>{});
  }

  @override
  Future<void> markAllRead() async {
    await _dio.post('/rider/notifications/read-all', data: <String, dynamic>{});
  }

  /// `GET /notifications` may come back as a bare JSON array, or wrapped
  /// as `{ "data": [...] }` — the response shape isn't in the confirmed
  /// API contract, so both are tolerated.
  List<Map<String, dynamic>> _extractList(dynamic body) {
    if (body is List) {
      return body
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (body is Map) {
      final data = body['data'];
      if (data is List) {
        return data
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    }
    return const [];
  }
}
