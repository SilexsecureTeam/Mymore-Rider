import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mymore_rider/core/network/api_exception.dart';
import 'package:mymore_rider/data/models/order.dart';
import 'package:mymore_rider/data/providers.dart';
import 'package:mymore_rider/data/repositories/order_repository.dart';
import 'package:mymore_rider/features/orders/available_orders_screen.dart';
import 'package:mymore_rider/features/orders/delivery_flow_controller.dart';

DeliveryOrder _order(int id, String pickup) => DeliveryOrder.fromJson({
  'id': id,
  'status': 'pending',
  'pickup_address': pickup,
  'dropoff_address': 'Drop $id',
  'price': 2500,
  'rider_earning': 1800,
  'distance_km': 4.2,
  'payment_method': 'cash',
  'payment_status': 'pending',
});

class _Orders extends MockOrderRepository {
  _Orders(this.available, {this.acceptError});
  final List<DeliveryOrder> available;
  final ApiException? acceptError;
  final accepted = <String>[];

  @override
  Future<List<DeliveryOrder>> fetchAvailableOrders() async => available;

  @override
  Future<void> acceptOrder(String orderId) async {
    if (acceptError != null) throw acceptError!;
    accepted.add(orderId);
  }

  @override
  Future<DeliveryOrder> fetchOrder(String orderId) async =>
      available.firstWhere((o) => o.id == orderId);
}

Future<ProviderContainer> _pump(WidgetTester tester, _Orders orders) async {
  final container = ProviderContainer(
    overrides: [
      orderRepositoryProvider.overrideWithValue(orders),
      currentRiderIdProvider.overrideWithValue('9'),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: AvailableOrdersScreen()),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets('lists every pending order, not just the newest', (tester) async {
    await _pump(tester, _Orders([_order(7, 'Ikeja'), _order(5, 'Lekki')]));

    expect(find.text('2 orders waiting for a rider'), findsOneWidget);
    expect(find.text('ORDER #7'), findsOneWidget);
    expect(find.text('ORDER #5'), findsOneWidget);
    expect(find.text('Accept Order'), findsNWidgets(2));
  });

  testWidgets('shows an empty state when nothing is waiting', (tester) async {
    await _pump(tester, _Orders(const []));
    expect(find.textContaining('No pending orders'), findsOneWidget);
  });

  testWidgets('a failed accept shows why and leaves the rider free', (
    tester,
  ) async {
    final container = await _pump(
      tester,
      _Orders(
        [_order(7, 'Ikeja'), _order(5, 'Lekki')],
        acceptError: const ServerException('Order already taken.', 409),
      ),
    );

    await tester.tap(find.text('Accept Order').first);
    await tester.pumpAndSettle();

    expect(find.text('Order already taken.'), findsOneWidget);
    final flow = container.read(deliveryFlowControllerProvider);
    expect(flow.stage, DeliveryStage.idle);
    expect(flow.order, isNull);
    // The rider can go straight on to another order.
    expect(find.text('Accept Order'), findsNWidgets(2));
  });
}
