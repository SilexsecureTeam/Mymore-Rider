import 'package:dio/dio.dart';
import '../models/wallet.dart';
import 'wallet_repository.dart';

/// HTTP-backed [WalletRepository]. Merges `GET /wallet` (balances) and
/// `GET /wallet/transactions` (ride list) into the single [WalletSummary]
/// shape the UI expects — see [WalletSummary.merge].
class HttpWalletRepository implements WalletRepository {
  HttpWalletRepository(this._dio);

  final Dio _dio;

  @override
  Future<WalletSummary> fetchWalletSummary() async {
    final results = await Future.wait([
      _dio.get('/rider/wallet'),
      _dio.get('/rider/wallet/transactions'),
    ]);

    final walletBody = results[0].data;
    final walletJson = walletBody is Map
        ? Map<String, dynamic>.from(
            (walletBody['data'] is Map ? walletBody['data'] : walletBody)
                as Map,
          )
        : <String, dynamic>{};

    final transactions = _extractList(
      results[1].data,
    ).map(RideSummary.fromJson).toList();

    return WalletSummary.merge(wallet: walletJson, transactions: transactions);
  }

  /// `GET /wallet/transactions` may come back as a bare JSON array, or
  /// wrapped as `{ "data": [...] }` — the response shape isn't in the
  /// confirmed API contract, so both are tolerated.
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
