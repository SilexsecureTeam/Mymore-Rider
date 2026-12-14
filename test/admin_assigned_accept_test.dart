import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mymore_rider/core/network/api_exception.dart';
import 'package:mymore_rider/data/models/order.dart';
import 'package:mymore_rider/data/providers.dart';
import 'package:mymore_rider/data/repositories/order_repository.dart';
import 'package:mymore_rider/features/orders/delivery_flow_controller.dart';

DeliveryOrder _order({required String? riderId, String status = 'assigned'}) =>
    DeliveryOrder.fromJson({
      'id': 7,
      'status': status,
      'pickup_address': 'A',
      'dropoff_address': 'B',
      'price': 2500,
      'payment_method': 'cash',
      'payment_status': 'pending',
      if (riderId != null) 'assigned_rider_id': int.parse(riderId),
    });

class _Repo extends MockOrderRepository {
  _Repo(this.fresh);
  final DeliveryOrder fresh;
  @override
  Future<void> acceptOrder(String orderId) async =>
      throw const ServerException('Order already assigned.', 409);
  @override
  Future<DeliveryOrder> fetchOrder(String orderId) async => fresh;
}

Future<DeliveryFlowController> _run(DeliveryOrder fresh, ProviderContainer c) async {
  final flow = c.read(deliveryFlowControllerProvider.notifier);
  flow.state = DeliveryFlowState(
    stage: DeliveryStage.incomingOrder,
    order: _order(riderId: null),
  );
  await flow.accept();
  return flow;
}

void main() {
  ProviderContainer make(DeliveryOrder fresh) {
    final c = ProviderContainer(overrides: [
      orderRepositoryProvider.overrideWithValue(_Repo(fresh)),
      currentRiderIdProvider.overrideWithValue('9'),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  test('admin already assigned it to me: accepting continues', () async {
    final c = make(_order(riderId: '9'));
    await _run(_order(riderId: '9'), c);
    expect(c.read(deliveryFlowControllerProvider).stage,
        DeliveryStage.rideConfirmed);
  });

  test('already assigned to another rider: accepting fails', () async {
    final c = make(_order(riderId: '4'));
    await _run(_order(riderId: '4'), c);
    final s = c.read(deliveryFlowControllerProvider);
    expect(s.stage, isNot(DeliveryStage.rideConfirmed));
    expect(s.error, 'Order already assigned.');
  });
}
