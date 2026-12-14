import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mymore_rider/data/models/order.dart';
import 'package:mymore_rider/data/repositories/http_order_repository.dart';

void main() {
  test('only this rider can resume an existing assignment', () {
    final order = DeliveryOrder.fromJson({
      'id': 42,
      'assigned_rider_id': 9,
      'status': 'assigned',
    });
    expect(order.isAssignedTo('9'), isTrue);
    expect(order.isAssignedTo('8'), isFalse);
    expect(order.isAssignedTo(null), isFalse);
    expect(
      DeliveryOrder.fromJson({
        'assigned_rider_id': 9,
        'status': 'cancelled',
      }).isAssignedTo('9'),
      isFalse,
    );
  });
  test('receiver differs from customer and fare differs from earnings', () {
    final order = DeliveryOrder.fromJson({
      'data': {
        'order': {
          'id': 42,
          'assigned_rider_id': 9,
          'price': '700',
          'rider_earning': '500',
          'receiver_name': 'Receiver',
          'receiver_phone': '0802',
          'sender_name': 'Sender',
          'sender_phone': '0801',
          'customer': {'name': 'Account owner', 'phone': '0800'},
        },
      },
    });
    expect(order.customerName, 'Receiver');
    expect(order.customerPhone, '0802');
    expect(order.senderName, 'Sender');
    expect(order.amountDue, 700);
    expect(order.payoutAmount, 500);
    expect(order.assignedRiderId, '9');
  });
  test('open offers wait 30 seconds and exclude assigned orders', () async {
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          handler.resolve(
            Response(
              requestOptions: request,
              data: [
                {'id': 3, 'created_at': DateTime.now().toIso8601String()},
                {
                  'id': 2,
                  'created_at': DateTime.now()
                      .subtract(const Duration(seconds: 60))
                      .toIso8601String(),
                },
                {
                  'id': 4,
                  'assigned_rider_id': 8,
                  'created_at': DateTime.now()
                      .subtract(const Duration(seconds: 60))
                      .toIso8601String(),
                },
              ],
            ),
          );
        },
      ),
    );
    expect((await HttpOrderRepository(dio).fetchNextOrder())?.id, '2');
  });
}
