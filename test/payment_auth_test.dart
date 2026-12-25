import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mymore_rider/core/network/auth_interceptor.dart';
import 'package:mymore_rider/data/models/order.dart';
import 'package:mymore_rider/data/models/virtual_account.dart';
import 'package:mymore_rider/data/repositories/http_payment_repository.dart';

void main() {
  test('rider collection uses session bearer and server-owned fare', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://payments.example.test'));
    dio.interceptors.add(
      AuthInterceptor(readToken: () async => 'rider-session'),
    );
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          expect(request.path, '/v1/rider/payments/virtual-account');
          expect(request.headers['Authorization'], 'Bearer rider-session');
          expect(request.headers.containsKey('x-api-key'), isFalse);
          expect(request.data, {'orderId': '42'});
          handler.resolve(
            Response(
              requestOptions: request,
              data: {
                'transactionId': 'transaction',
                'amount': 700,
                'status': 'pending',
                'account': {'accountNumber': '1234567890'},
              },
            ),
          );
        },
      ),
    );
    final account = await HttpPaymentRepository(
      dio,
    ).requestVirtualAccount(DeliveryOrder.fromJson({'id': 42, 'price': 1}));
    expect(account.amount, 700);
  });

  test('status requests bind transaction to current order', () async {
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          expect(request.path, '/v1/rider/payments/transaction');
          expect(request.queryParameters, {'orderId': '42'});
          handler.resolve(
            Response(
              requestOptions: request,
              data: {'status': 'paid', 'confirmedWithBackend': false},
            ),
          );
        },
      ),
    );
    final result = await HttpPaymentRepository(
      dio,
    ).fetchStatus('transaction', orderId: '42');
    expect(result.isPaid, isTrue);
    expect(result.confirmedWithBackend, isFalse);
  });

  test('gateway settlement alone is not main API confirmation', () {
    expect(
      VirtualAccount.fromJson({'status': 'paid'}).confirmedWithBackend,
      isFalse,
    );
    expect(
      VirtualAccount.fromJson({
        'status': 'paid',
        'confirmedWithBackend': true,
      }).confirmedWithBackend,
      isTrue,
    );
  });
}
