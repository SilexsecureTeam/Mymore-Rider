import 'package:dio/dio.dart';
import '../models/call_ticket.dart';
import 'call_repository.dart';

class HttpCallRepository implements CallRepository {
  HttpCallRepository(this._dio);
  final Dio _dio;

  @override
  Future<CallTicket> getTicket(String orderId) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/rider/orders/$orderId/call',
    );
    return CallTicket.fromJson(response.data ?? const {});
  }
}
