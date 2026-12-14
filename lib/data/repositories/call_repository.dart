import '../models/call_ticket.dart';

abstract class CallRepository {
  /// Joins the call for [orderId]; returns the room and a fresh token.
  Future<CallTicket> getTicket(String orderId);
}
