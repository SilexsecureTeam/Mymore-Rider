import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mymore_rider/data/models/order.dart';
import 'package:mymore_rider/data/providers.dart';
import 'package:mymore_rider/data/repositories/order_repository.dart';
import 'package:mymore_rider/data/repositories/http_order_repository.dart';
import 'package:mymore_rider/features/orders/delivery_flow_controller.dart';
import 'package:mymore_rider/features/orders/confirm_delivery_photo_screen.dart';

class Orders extends MockOrderRepository {
  DeliveryOrder current = DeliveryOrder.fromJson({
    'id': 42,
    'assigned_rider_id': 9,
    'status': 'in_transit',
    'payment_status': 'paid',
  });
  Object? failure;
  int writes = 0;
  @override
  Future<DeliveryOrder?> fetchActiveOrder() async => current;
  @override
  Future<DeliveryOrder> fetchOrder(String id) async {
    if (failure != null) throw failure!;
    return current;
  }

  @override
  Future<void> completeDelivery(
    String id, {
    required Uint8List photo,
    required String confirmationCode,
    bool cashCollected = false,
  }) async {
    writes++;
  }
}

void main() {
  for (final outcome in ['reassigned', 'cancelled', 'revoked', 'offline']) {
    test('active paid delivery handles $outcome', () async {
      final orders = Orders();
      final container = ProviderContainer(
        overrides: [
          orderRepositoryProvider.overrideWithValue(orders),
          currentRiderIdProvider.overrideWithValue('9'),
        ],
      );
      addTearDown(container.dispose);
      final flow = container.read(deliveryFlowControllerProvider.notifier);
      await flow.resumeActiveOrder();
      expect(
        container.read(deliveryFlowControllerProvider).stage,
        DeliveryStage.rideStarted,
      );
      if (outcome == 'reassigned') {
        orders.current = DeliveryOrder.fromJson({
          'id': 42,
          'assigned_rider_id': 10,
          'status': 'assigned',
        });
      }
      if (outcome == 'cancelled') {
        orders.current = DeliveryOrder.fromJson({
          'id': 42,
          'assigned_rider_id': 9,
          'status': 'cancelled',
        });
      }
      if (outcome == 'revoked' || outcome == 'offline') {
        orders.failure = DioException(
          requestOptions: RequestOptions(),
          response: outcome == 'revoked'
              ? Response(requestOptions: RequestOptions(), statusCode: 403)
              : null,
        );
      }
      await flow.refreshActiveOrder();
      final state = container.read(deliveryFlowControllerProvider);
      if (outcome == 'offline') {
        expect(state.order?.id, '42');
        expect(state.error, isNotNull);
      } else {
        expect(state.order, isNull);
        expect(state.notice, isNotEmpty);
      }
      await flow.submitDeliveryPhoto(Uint8List.fromList([1]), '1234');
      expect(orders.writes, 0);
    });
  }
  test('delivery posts code and photo together', () async {
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (r, h) {
          expect(r.path, '/rider/orders/42/delivered');
          final form = r.data as FormData;
          expect(Map.fromEntries(form.fields)['confirmation_code'], '0123');
          expect(form.files.single.key, 'photos[]');
          h.resolve(Response(requestOptions: r, data: {'success': true}));
        },
      ),
    );
    await HttpOrderRepository(dio).completeDelivery(
      '42',
      photo: Uint8List.fromList([1]),
      confirmationCode: '0123',
    );
  });
  testWidgets('code input exists before taking photo', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: ConfirmDeliveryPhotoScreen()),
      ),
    );
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('DELIVERY CODE'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '0123');
    expect(find.text('0123'), findsOneWidget);
  });
}
