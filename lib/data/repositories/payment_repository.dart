import '../models/order.dart';
import '../models/virtual_account.dart';

abstract class PaymentRepository {
  Future<VirtualAccount> requestVirtualAccount(DeliveryOrder order);

  Future<VirtualAccount> fetchStatus(
    String paymentId, {
    required String orderId,
  });
}
