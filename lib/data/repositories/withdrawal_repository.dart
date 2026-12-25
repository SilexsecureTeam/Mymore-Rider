import '../models/withdrawal.dart';

/// Withdrawal boundary. [HttpWithdrawalRepository] (in
/// `http_withdrawal_repository.dart`) is the real implementation, bound in
/// `lib/data/providers.dart`.
abstract class WithdrawalRepository {
  /// `GET /withdrawals`.
  Future<List<WithdrawalRequest>> listWithdrawals();

  /// `POST /withdrawals`.
  Future<WithdrawalRequest> requestWithdrawal({
    required double amount,
    String? bankDetails,
    String? bankAccount,
    String? bankLastFour,
  });
}

class MockWithdrawalRepository implements WithdrawalRepository {
  final List<WithdrawalRequest> _withdrawals = [];

  @override
  Future<List<WithdrawalRequest>> listWithdrawals() async {
    await Future.delayed(const Duration(milliseconds: 400));
    return List.unmodifiable(_withdrawals);
  }

  @override
  Future<WithdrawalRequest> requestWithdrawal({
    required double amount,
    String? bankDetails,
    String? bankAccount,
    String? bankLastFour,
  }) async {
    await Future.delayed(const Duration(milliseconds: 700));
    final withdrawal = WithdrawalRequest(
      id: 'mock-${DateTime.now().millisecondsSinceEpoch}',
      amount: amount,
      status: 'pending',
      bankDetails: bankDetails ?? '',
      bankAccount: bankAccount ?? '',
      bankLastFour: bankLastFour ?? '',
      createdAt: DateTime.now(),
    );
    _withdrawals.insert(0, withdrawal);
    return withdrawal;
  }
}
