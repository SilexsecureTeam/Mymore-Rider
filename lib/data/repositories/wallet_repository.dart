import '../models/wallet.dart';

abstract class WalletRepository {
  Future<WalletSummary> fetchWalletSummary();
}

class MockWalletRepository implements WalletRepository {
  @override
  Future<WalletSummary> fetchWalletSummary() async {
    await Future.delayed(const Duration(milliseconds: 500));
    final now = DateTime.now();
    return WalletSummary(
      totalBalance: 45000.00,
      cashAtHand: 12500.00,
      bonusesEarned: 3200.00,
      todaysEarnings: 124.50,
      todaysCompletedTrips: 12,
      todaysRides: [
        RideSummary(
          orderId: 'Order #8492-A',
          time: DateTime(now.year, now.month, now.day, 14, 30),
          distanceKm: 15.5,
          amount: 1200,
          completed: true,
          pickupAddress: '1042 Market St, Suite 200',
          dropoffAddress: '850 Bryant St, Apt 4B',
          customerName: 'Sarah Jenkins',
          paymentMethodLabel: 'Cash Collected',
        ),
        RideSummary(
          orderId: 'Order #8491-B',
          time: DateTime(now.year, now.month, now.day, 13, 15),
          distanceKm: 5.2,
          amount: 850,
          completed: true,
          pickupAddress: '220 Reade St, Suite 4',
          dropoffAddress: '77 Chambers St, Apt 12',
          customerName: 'Michael Obi',
          paymentMethodLabel: 'Transfer Confirmed',
        ),
        RideSummary(
          orderId: 'Order #8486-C',
          time: DateTime(now.year, now.month, now.day, 10, 45),
          distanceKm: 8.0,
          amount: 1050,
          completed: true,
          pickupAddress: '18 Warren St',
          dropoffAddress: '123 Logistics Blvd, Apt 4B',
          customerName: 'Amaka Chukwu',
          paymentMethodLabel: 'Cash Collected',
        ),
      ],
    );
  }
}
