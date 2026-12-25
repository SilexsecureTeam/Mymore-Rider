import 'dart:typed_data';

import 'package:dio/dio.dart';
import '../models/order.dart';
import 'order_repository.dart';

/// HTTP-backed [OrderRepository]. Endpoints are scoped under `/rider/...`
/// per the live Postman collection.
class HttpOrderRepository implements OrderRepository {
  HttpOrderRepository(this._dio);

  final Dio _dio;

  @override
  Future<DeliveryOrder?> fetchNextOrder() async {
    final response = await _dio.get('/rider/orders/available');
    final now = DateTime.now();
    final orders = _extractList(response.data)
        .map(DeliveryOrder.fromJson)
        .where(
          (order) =>
              order.assignedRiderId == null &&
              order.createdAt != null &&
              now.difference(order.createdAt!) >= const Duration(seconds: 30),
        )
        .toList();
    if (orders.isEmpty) return null;
    // The list comes back oldest-first, which kept surfacing a stale order;
    // offer the most recent one instead.
    orders.sort(
      (a, b) => (int.tryParse(b.id) ?? 0).compareTo(int.tryParse(a.id) ?? 0),
    );
    return orders.first;
  }

  @override
  Future<List<DeliveryOrder>> fetchAvailableOrders() async {
    final response = await _dio.get('/rider/orders/available');
    final orders = _extractList(response.data)
        .map(DeliveryOrder.fromJson)
        .where((order) => order.id.isNotEmpty && order.assignedRiderId == null)
        .toList();
    orders.sort(
      (a, b) => (int.tryParse(b.id) ?? 0).compareTo(int.tryParse(a.id) ?? 0),
    );
    return orders;
  }

  // Allowlist, not a denylist: an unknown or new backend status must never
  // be treated as "this rider is mid-delivery", or the app reopens onto a
  // job they never accepted.
  static const _inProgressStatuses = {
    'assigned',
    'accepted',
    'picked_up',
    'pickedup',
    'in_transit',
    'intransit',
    'on_the_way',
    'arrived',
  };

  @override
  Future<List<DeliveryOrder>> fetchOrderHistory() async {
    final response = await _dio.get('/rider/orders');
    final orders = _extractList(
      response.data,
    ).map(DeliveryOrder.fromJson).toList();
    orders.sort(
      (a, b) =>
          (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)),
    );
    return orders;
  }

  @override
  Future<DeliveryOrder?> fetchActiveOrder() async {
    final response = await _dio.get('/rider/orders');
    for (final json in _extractList(response.data)) {
      final order = DeliveryOrder.fromJson(json);
      if (_inProgressStatuses.contains(order.status.replaceAll('-', '_'))) {
        return order;
      }
    }
    return null;
  }

  @override
  Future<DeliveryOrder> fetchOrder(String orderId) async {
    final response = await _dio.get('/rider/orders/$orderId');
    final body = response.data;
    return DeliveryOrder.fromJson(
      body is Map ? Map<String, dynamic>.from(body) : const {},
    );
  }

  // A zero-length POST body is rejected with a 403 by the edge/WAF in
  // front of the API before it ever reaches Laravel — always send `{}`
  // explicitly on bodyless action endpoints.
  @override
  Future<void> acceptOrder(String orderId) async {
    await _dio.post('/rider/orders/$orderId/accept', data: <String, dynamic>{});
  }

  @override
  Future<void> markPickedUp(String orderId, {required Uint8List photo}) async {
    await _dio.post(
      '/rider/orders/$orderId/picked-up',
      data: FormData.fromMap({
        'photos[]': MultipartFile.fromBytes(photo, filename: 'pickup.jpg'),
      }),
    );
  }

  @override
  Future<void> markInTransit(String orderId) async {
    await _dio.post(
      '/rider/orders/$orderId/in-transit',
      data: <String, dynamic>{},
    );
  }

  @override
  Future<void> cancelOrder(String orderId, String reason) async {
    await _dio.post('/rider/orders/$orderId/cancel', data: {'reason': reason});
  }

  // No payment-collection endpoint is documented in the API contract — see
  // the interface doc comment. Treated as local rider self-attestation;
  // the authoritative state change happens in completeDelivery below.
  @override
  Future<bool> submitCashPayment(String orderId) async => true;

  @override
  Future<bool> submitTransferConfirmation(String orderId) async => true;

  // No documented photo-upload/verification endpoint exists in the API
  // contract — deliberately not guessed. Callers (delivery flow controller
  // and the verification screen) catch this and surface a "not available
  // yet" state instead of crashing or stalling the delivery flow.

  @override
  Future<void> completeDelivery(
    String orderId, {
    required Uint8List photo,
    required String confirmationCode,
    bool cashCollected = false,
  }) async {
    await _dio.post(
      '/rider/orders/$orderId/delivered',
      data: FormData.fromMap({
        'photos[]': MultipartFile.fromBytes(photo, filename: 'delivery.jpg'),
        'confirmation_code': confirmationCode,
        // Without this the backend never learns the rider took cash, so the
        // customer kept being asked to pay.
        // Multipart sends text, and Laravel's boolean rule rejects "true";
        // it only accepts 1/0 in this form.
        'cash_collected': cashCollected ? '1' : '0',
      }),
    );
  }

  @override
  Future<void> setAvailability(bool available) async {
    await _dio.post('/rider/availability', data: {'available': available});
  }

  @override
  Future<void> pushLocation({
    required double lat,
    required double lng,
    double? heading,
    double? speed,
  }) async {
    await _dio.post(
      '/rider/location',
      data: {'lat': lat, 'lng': lng, 'heading': ?heading, 'speed': ?speed},
    );
  }

  /// `GET /orders/available` may come back as a bare JSON array, or wrapped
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
