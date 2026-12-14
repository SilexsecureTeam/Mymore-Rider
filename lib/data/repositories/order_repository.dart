import 'dart:typed_data';

import 'package:latlong2/latlong.dart';
import '../models/order.dart';

/// Order/delivery boundary. [HttpOrderRepository] (in
/// `http_order_repository.dart`) is the real implementation, bound in
/// `lib/data/providers.dart`.
abstract class OrderRepository {
  /// The next available order for this rider, or `null` if none is
  /// currently waiting (`GET /orders/available`).
  Future<DeliveryOrder?> fetchNextOrder();

  /// Every open, unassigned order, newest first, so the rider can pick which
  /// one to take (`GET /orders/available`).
  Future<List<DeliveryOrder>> fetchAvailableOrders();

  /// This rider's in-progress order (accepted but not yet delivered or
  /// cancelled), or `null` — used to resume a delivery after an app restart
  /// (`GET /orders`).
  Future<DeliveryOrder?> fetchActiveOrder();

  /// `GET /orders/{id}` — used to watch for the customer's payment before
  /// pickup.
  Future<DeliveryOrder> fetchOrder(String orderId);

  /// Every order this rider has handled, newest first (`GET /orders`).
  Future<List<DeliveryOrder>> fetchOrderHistory();

  /// `POST /orders/{id}/accept`.
  Future<void> acceptOrder(String orderId);

  /// `POST /orders/{id}/picked-up`.
  /// `POST /orders/{id}/picked-up` — the API requires photo evidence with
  /// the call itself; there is no separate upload endpoint.
  Future<void> markPickedUp(String orderId, {required Uint8List photo});

  /// `POST /orders/{id}/in-transit`.
  Future<void> markInTransit(String orderId);

  /// `POST /orders/{id}/cancel`.
  Future<void> cancelOrder(String orderId, String reason);

  /// Returns true if the cash amount was accepted.
  ///
  /// No payment-collection endpoint is documented in the API contract —
  /// this is treated as local rider self-attestation (matching the
  /// mockup's UX); the authoritative state change happens via
  /// [completeDelivery] (`POST /orders/{id}/delivered`).
  Future<bool> submitCashPayment(String orderId);

  /// Rider confirms they initiated/received a bank transfer. See
  /// [submitCashPayment] for why this doesn't hit a dedicated endpoint.
  Future<bool> submitTransferConfirmation(String orderId);

  /// `POST /orders/{id}/delivered`.
  /// `POST /orders/{id}/delivered` — requires photo evidence plus the
  /// delivery code the customer reads out.
  Future<void> completeDelivery(
    String orderId, {
    required Uint8List photo,
    required String confirmationCode,
    bool cashCollected = false,
  });

  /// `POST /availability`.
  Future<void> setAvailability(bool available);

  /// `POST /location`.
  Future<void> pushLocation({
    required double lat,
    required double lng,
    double? heading,
    double? speed,
  });
}

class MockOrderRepository implements OrderRepository {
  @override
  Future<List<DeliveryOrder>> fetchOrderHistory() async => const [];

  @override
  Future<List<DeliveryOrder>> fetchAvailableOrders() async {
    final order = await fetchNextOrder();
    return order == null ? const [] : [order];
  }

  @override
  Future<DeliveryOrder?> fetchActiveOrder() async => null;

  @override
  Future<DeliveryOrder> fetchOrder(String orderId) async =>
      (await fetchNextOrder())!;

  final Map<String, int> _cashAttempts = {};

  @override
  Future<DeliveryOrder?> fetchNextOrder() async {
    await Future.delayed(const Duration(milliseconds: 1200));
    return DeliveryOrder(
      id: 'ORD-8493-A',
      payoutAmount: 18.50,
      distanceKm: 4.2,
      etaMinutes: 18,
      pickupLabel: 'Pickup Location',
      pickupAddress: '1042 Market St, Suite 200',
      pickupMerchant: 'Merchant: StarTech Supplies',
      pickupLatLng: const LatLng(37.7793, -122.4193),
      dropoffLabel: 'Drop-off Location',
      dropoffAddress: '850 Bryant St, Apt 4B',
      dropoffLatLng: const LatLng(37.7755, -122.4032),
      dropoffNote: "Customer note: 'Leave at front door'",
      senderName: 'John Doe',
      senderPhone: '+234 803 555 0198',
      customerName: 'Sarah Jenkins',
      customerPhone: '+234 802 555 0142',
      amountDue: 15.00,
      parcelCode: '49667',
    );
  }

  @override
  Future<void> acceptOrder(String orderId) async {
    await Future.delayed(const Duration(milliseconds: 400));
  }

  @override
  Future<void> markPickedUp(String orderId, {required Uint8List photo}) async {
    await Future.delayed(const Duration(milliseconds: 400));
  }

  @override
  Future<void> markInTransit(String orderId) async {
    await Future.delayed(const Duration(milliseconds: 400));
  }

  @override
  Future<void> cancelOrder(String orderId, String reason) async {
    await Future.delayed(const Duration(milliseconds: 400));
  }

  @override
  Future<bool> submitCashPayment(String orderId) async {
    await Future.delayed(const Duration(milliseconds: 1100));
    final attempt = (_cashAttempts[orderId] ?? 0) + 1;
    _cashAttempts[orderId] = attempt;
    // First attempt simulates a pending/failed confirmation so the retry
    // state in the mockup is reachable; subsequent attempts succeed.
    return attempt >= 2;
  }

  @override
  Future<bool> submitTransferConfirmation(String orderId) async {
    await Future.delayed(const Duration(milliseconds: 1400));
    return true;
  }

  @override
  Future<void> completeDelivery(
    String orderId, {
    required Uint8List photo,
    required String confirmationCode,
    bool cashCollected = false,
  }) async {
    await Future.delayed(const Duration(milliseconds: 500));
  }

  @override
  Future<void> setAvailability(bool available) async {
    await Future.delayed(const Duration(milliseconds: 300));
  }

  @override
  Future<void> pushLocation({
    required double lat,
    required double lng,
    double? heading,
    double? speed,
  }) async {
    await Future.delayed(const Duration(milliseconds: 100));
  }
}
