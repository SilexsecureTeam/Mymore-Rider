import 'package:dio/dio.dart';
import '../models/order.dart';
import '../models/virtual_account.dart';
import 'payment_repository.dart';

class HttpPaymentRepository implements PaymentRepository {
  HttpPaymentRepository(this._dio);
  final Dio _dio;

  @override
  Future<VirtualAccount> requestVirtualAccount(DeliveryOrder order) async {
    // Railway validates ownership and reads the fare from the main API.
    final response = await _dio.post<Map<String, dynamic>>(
      '/v1/rider/payments/virtual-account',
      data: {'orderId': order.id},
    );
    return VirtualAccount.fromJson(response.data ?? const {});
  }

  @override
  Future<VirtualAccount> fetchStatus(
    String paymentId, {
    required String orderId,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/v1/rider/payments/${Uri.encodeComponent(paymentId)}',
      queryParameters: {'orderId': orderId},
    );
    return VirtualAccount.fromJson(response.data ?? const {});
  }
}
