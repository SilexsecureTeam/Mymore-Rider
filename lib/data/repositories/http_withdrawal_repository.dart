import 'package:dio/dio.dart';
import '../models/withdrawal.dart';
import 'withdrawal_repository.dart';

/// HTTP-backed [WithdrawalRepository]. Endpoints are scoped under
/// `/rider/...` per the live Postman collection.
class HttpWithdrawalRepository implements WithdrawalRepository {
  HttpWithdrawalRepository(this._dio);

  final Dio _dio;

  @override
  Future<List<WithdrawalRequest>> listWithdrawals() async {
    final response = await _dio.get('/rider/withdrawals');
    return _extractList(response.data).map(WithdrawalRequest.fromJson).toList();
  }

  @override
  Future<WithdrawalRequest> requestWithdrawal({
    required double amount,
    String? bankDetails,
    String? bankAccount,
    String? bankLastFour,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/rider/withdrawals',
      data: {
        'amount': amount,
        'bank_details': ?bankDetails,
        'bank_account': ?bankAccount,
        'bank_last_four': ?bankLastFour,
      },
    );
    final body = response.data ?? const {};
    final data = body['data'] is Map
        ? Map<String, dynamic>.from(body['data'] as Map)
        : body;
    return WithdrawalRequest.fromJson(data);
  }

  /// `GET /withdrawals` may come back as a bare JSON array, or wrapped as
  /// `{ "data": [...] }` — the response shape isn't in the confirmed API
  /// contract, so both are tolerated.
  List<Map<String, dynamic>> _extractList(dynamic body) {
    if (body is List) {
      return body
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (body is Map) {
      final data = body['data'];
      if (data is List) {
        return data
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    }
    return const [];
  }
}
