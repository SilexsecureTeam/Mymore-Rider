import '../../core/utils/json_map_extensions.dart';

class WithdrawalRequest {
  const WithdrawalRequest({
    required this.id,
    required this.amount,
    required this.status,
    required this.bankDetails,
    required this.bankAccount,
    required this.bankLastFour,
    required this.createdAt,
  });

  final String id;
  final double amount;
  final String status;
  final String bankDetails;
  final String bankAccount;
  final String bankLastFour;
  final DateTime createdAt;

  /// Best-effort parse of a `GET/POST /withdrawals` row — the response
  /// shape isn't in the confirmed API contract, so every field defaults
  /// rather than throwing when a key is missing or named differently.
  factory WithdrawalRequest.fromJson(Map<String, dynamic> json) {
    return WithdrawalRequest(
      id: json.stringOrNull('id') ?? '',
      amount: json.doubleOrZero('amount'),
      status: json.stringOrNull('status') ?? 'pending',
      bankDetails: json.stringOrEmpty('bank_details'),
      bankAccount: json.stringOrEmpty('bank_account'),
      bankLastFour: json.stringOrEmpty('bank_last_four'),
      createdAt: json.dateTimeOrNull('created_at') ?? DateTime.now(),
    );
  }
}
