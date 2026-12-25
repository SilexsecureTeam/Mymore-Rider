import '../../core/utils/json_map_extensions.dart';

class RideSummary {
  const RideSummary({
    required this.orderId,
    required this.time,
    required this.distanceKm,
    required this.amount,
    required this.completed,
    required this.pickupAddress,
    required this.dropoffAddress,
    required this.customerName,
    required this.paymentMethodLabel,
  });

  final String orderId;
  final DateTime time;
  final double distanceKm;
  final double amount;
  final bool completed;

  /// Receipt detail shown on the order-detail ("View Order") screen.
  final String pickupAddress;
  final String dropoffAddress;
  final String customerName;
  final String paymentMethodLabel;

  /// Best-effort parse of a `GET /wallet/transactions` row. The response
  /// shape isn't in the confirmed API contract, so every field defaults
  /// rather than throwing when a key is missing or named differently.
  factory RideSummary.fromJson(Map<String, dynamic> json) {
    final status = json.stringOrEmpty('status').toLowerCase();
    return RideSummary(
      orderId: json.stringOrNull('order_id') ?? json.stringOrNull('id') ?? '',
      time:
          json.dateTimeOrNull('created_at') ??
          json.dateTimeOrNull('date') ??
          DateTime.now(),
      distanceKm: json.doubleOrZero('distance_km'),
      amount: json.doubleOrZero('amount'),
      completed: json['completed'] != null
          ? json.boolOrFalse('completed')
          : (status.isEmpty || status == 'completed' || status == 'success'),
      pickupAddress: json.stringOrEmpty('pickup_address'),
      dropoffAddress: json.stringOrEmpty('dropoff_address'),
      customerName: json.stringOrEmpty('customer_name'),
      paymentMethodLabel:
          json.stringOrNull('payment_method') ??
          json.stringOrEmpty('description'),
    );
  }
}

class WalletSummary {
  const WalletSummary({
    required this.totalBalance,
    required this.cashAtHand,
    required this.bonusesEarned,
    required this.todaysRides,
    required this.todaysEarnings,
    required this.todaysCompletedTrips,
  });

  final double totalBalance;
  final double cashAtHand;
  final double bonusesEarned;
  final List<RideSummary> todaysRides;
  final double todaysEarnings;
  final int todaysCompletedTrips;

  /// Merges the two real endpoints (`GET /wallet` for balances, `GET
  /// /wallet/transactions` for the ride list) into this UI-facing shape.
  /// Neither response shape is in the confirmed API contract, so balance
  /// fields default to zero and "today" is computed client-side by
  /// filtering transactions to the current calendar day rather than
  /// trusting an assumed `todays_earnings` key that may not exist.
  factory WalletSummary.merge({
    required Map<String, dynamic> wallet,
    required List<RideSummary> transactions,
  }) {
    final now = DateTime.now();
    final todaysRides = transactions
        .where(
          (r) =>
              r.time.year == now.year &&
              r.time.month == now.month &&
              r.time.day == now.day,
        )
        .toList();
    final computedEarnings = todaysRides
        .where((r) => r.completed)
        .fold<double>(0, (sum, r) => sum + r.amount);

    return WalletSummary(
      totalBalance: wallet.doubleOrZero('balance'),
      cashAtHand: wallet.doubleOrZero('cash_at_hand'),
      bonusesEarned: wallet.doubleOrZero('bonuses_earned'),
      todaysRides: todaysRides,
      todaysEarnings: wallet['todays_earnings'] != null
          ? wallet.doubleOrZero('todays_earnings')
          : computedEarnings,
      todaysCompletedTrips: todaysRides.where((r) => r.completed).length,
    );
  }
}
