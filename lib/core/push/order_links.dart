import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../data/repositories/order_repository.dart';
import '../../features/orders/delivery_flow_controller.dart';

/// A notification tapped before the rider was signed in and the shell was
/// up; the shell opens it once it can.
final pendingOrderLinkProvider =
    StateProvider<({String? orderId, String? status, String? type})?>(
      (ref) => null,
    );

/// Fetches the order and opens the in-app call/chat screen for it — used
/// for an `incoming_call`/`chat_message` push, which (unlike an ordinary
/// status push) always means a specific order, not "wherever this rider's
/// delivery flow currently is".
Future<void> openCallLink(
  GoRouter router,
  OrderRepository orders,
  String orderId,
) async {
  try {
    final order = await orders.fetchOrder(orderId);
    router.push('/order/call', extra: order);
  } catch (_) {}
}

Future<void> openChatLink(
  GoRouter router,
  OrderRepository orders,
  String orderId,
) async {
  try {
    final order = await orders.fetchOrder(orderId);
    router.push('/order/chat', extra: order);
  } catch (_) {}
}

/// Routes a parsed push/pending link to the right place: a specific
/// order's call/chat screen for `incoming_call`/`chat_message`, otherwise
/// wherever this rider's delivery flow currently is.
void openResolvedLink({
  required GoRouter router,
  required OrderRepository orders,
  required DeliveryFlowController flow,
  required ({String? orderId, String? status, String? type}) link,
}) {
  final orderId = link.orderId;
  if (orderId != null && link.type == 'incoming_call') {
    openCallLink(router, orders, orderId);
    return;
  }
  if (orderId != null && link.type == 'chat_message') {
    openChatLink(router, orders, orderId);
    return;
  }
  openOrderLink(router, flow, status: link.status);
}

/// Sends the rider wherever the notification's order now belongs: finished
/// work to ride history, a new job to the accept card, anything already
/// theirs back into the active delivery.
void openOrderLink(
  GoRouter router,
  DeliveryFlowController flow, {
  String? status,
}) {
  final s = (status ?? '').toLowerCase();

  if (s.contains('deliver') || s.contains('complet') || s.contains('cancel')) {
    router.go('/wallet');
    return;
  }

  router.go('/home');
  flow.openFromNotification(status);
}
