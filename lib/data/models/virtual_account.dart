import '../../core/utils/json_map_extensions.dart';

class VirtualAccount {
  const VirtualAccount({
    required this.paymentId,
    required this.accountNumber,
    required this.bankName,
    required this.accountName,
    required this.amount,
    required this.status,
    required this.confirmedWithBackend,
  });

  final String paymentId;
  final String accountNumber;
  final String bankName;
  final String accountName;
  final double amount;
  final String status;
  final bool confirmedWithBackend;

  bool get isPaid => status.toLowerCase() == 'paid';

  factory VirtualAccount.fromJson(Map<String, dynamic> json) {
    final account = json.mapOrEmpty('account');
    return VirtualAccount(
      paymentId: json.stringOrEmpty('transactionId'),
      accountNumber: account.stringOrEmpty('accountNumber'),
      bankName: account.stringOrNull('bankName') ?? 'Wema Bank',
      accountName: account.stringOrEmpty('accountName'),
      amount: json.doubleOrZero('amount'),
      status: json.stringOrNull('status') ?? 'pending',
      confirmedWithBackend: json.boolOrFalse('confirmedWithBackend'),
    );
  }
}
