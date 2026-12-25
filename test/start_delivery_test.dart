import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mymore_rider/core/network/api_exception.dart';
import 'package:mymore_rider/data/models/order.dart';
import 'package:mymore_rider/data/providers.dart';
import 'package:mymore_rider/data/repositories/order_repository.dart';
import 'package:mymore_rider/features/orders/delivery_flow_controller.dart';

DeliveryOrder _order(String status) => DeliveryOrder.fromJson({
  'id': 7,
  'status': status,
  'assigned_rider_id': 9,
  'pickup_address': 'A',
  'dropoff_address': 'B',
  'price': 2500,
  'payment_method': 'cash',
  'payment_status': 'pending',
});

class _Repo extends MockOrderRepository {
  final calls = <String>[];
  String status = 'assigned';
  bool failInTransit = false;

  @override
  Future<void> markPickedUp(String orderId, {required Uint8List photo}) async {
    calls.add('picked-up');
    status = 'picked_up';
  }

  @override
  Future<void> markInTransit(String orderId) async {
    calls.add('in-transit');
    if (failInTransit) throw const ServerException('Try again.', 500);
    status = 'in_transit';
  }

  @override
  Future<DeliveryOrder> fetchOrder(String orderId) async => _order(status);
}

void main() {
  test('pickup and in-transit are sent as two separate rider steps', () async {
    final repo = _Repo();
    final c = ProviderContainer(
      overrides: [
        orderRepositoryProvider.overrideWithValue(repo),
        currentRiderIdProvider.overrideWithValue('9'),
      ],
    );
    addTearDown(c.dispose);
    final flow = c.read(deliveryFlowControllerProvider.notifier);
    flow.state = DeliveryFlowState(
      stage: DeliveryStage.verifyingPackage,
      order: _order('assigned'),
      cashReceived: true,
    );

    expect(await flow.packageVerified(Uint8List(1)), isTrue);
    expect(repo.calls, ['picked-up']);
    expect(c.read(deliveryFlowControllerProvider).awaitingStart, isTrue);

    // A failed start keeps the button so the rider can retry.
    repo.failInTransit = true;
    await flow.startDelivery();
    expect(c.read(deliveryFlowControllerProvider).awaitingStart, isTrue);
    expect(c.read(deliveryFlowControllerProvider).busy, isFalse);

    repo.failInTransit = false;
    await flow.startDelivery();
    expect(repo.calls, ['picked-up', 'in-transit', 'in-transit']);
    expect(c.read(deliveryFlowControllerProvider).awaitingStart, isFalse);
  });
}
