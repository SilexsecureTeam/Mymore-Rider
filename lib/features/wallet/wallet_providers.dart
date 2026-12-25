import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/order.dart';
import '../../data/models/wallet.dart';
import '../../data/models/withdrawal.dart';
import '../../data/providers.dart';

final walletSummaryProvider = FutureProvider<WalletSummary>((ref) {
  return ref.read(walletRepositoryProvider).fetchWalletSummary();
});

final withdrawalsProvider = FutureProvider.autoDispose<List<WithdrawalRequest>>(
  (ref) {
    return ref.read(withdrawalRepositoryProvider).listWithdrawals();
  },
);

/// Built from the rider's orders rather than wallet transactions, which are
/// money movements and carry no addresses or order details.
final rideHistoryProvider = FutureProvider.autoDispose<List<DeliveryOrder>>((
  ref,
) {
  return ref.read(orderRepositoryProvider).fetchOrderHistory();
});
