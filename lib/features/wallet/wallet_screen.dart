import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/order.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/section_card.dart';
import '../shell/app_shell.dart';
import 'wallet_providers.dart';

class WalletScreen extends ConsumerWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(walletSummaryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Wallet')),
      body: summary.when(
        data: (data) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, kFloatingNavClearance),
          children: [
            GradientCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'TOTAL BALANCE',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    AppFormatters.currency(data.totalBalance),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _WalletMiniStat(
                          icon: Icons.payments_outlined,
                          label: 'Cash at Hand',
                          value: AppFormatters.currency(data.cashAtHand),
                        ),
                      ),
                      Expanded(
                        child: _WalletMiniStat(
                          icon: Icons.card_giftcard,
                          label: 'Bonuses Earned',
                          value: AppFormatters.currency(data.bonusesEarned),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => context.push('/wallet/withdraw'),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.12),
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white54),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.arrow_upward, size: 16),
                      label: const Text('Withdraw'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Text('Ride History', style: AppTextStyles.h3),
            const SizedBox(height: 10),
            const _RideHistory(),
          ],
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => const Center(child: Text('Could not load wallet')),
      ),
    );
  }
}

class _WalletMiniStat extends StatelessWidget {
  const _WalletMiniStat({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Colors.white, size: 18),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _RideHistory extends ConsumerWidget {
  const _RideHistory();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(rideHistoryProvider);
    return history.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => _HistoryMessage(
        text: 'Could not load your rides.',
        onRetry: () => ref.invalidate(rideHistoryProvider),
      ),
      data: (orders) => orders.isEmpty
          ? const _HistoryMessage(
              text: 'No rides yet. Completed deliveries will show here.',
            )
          : Column(
              children: [
                for (final order in orders) _OrderHistoryTile(order: order),
              ],
            ),
    );
  }
}

class _OrderHistoryTile extends StatelessWidget {
  const _OrderHistoryTile({required this.order});

  final DeliveryOrder order;

  @override
  Widget build(BuildContext context) {
    final created = order.createdAt;
    final (label, color) = _statusLabel(order.status);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  order.parcelCode.isEmpty
                      ? 'Order #${order.id}'
                      : order.parcelCode,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (created != null) ...[
            const SizedBox(height: 2),
            Text(
              '${AppFormatters.date(created)}  ·  ${AppFormatters.time(created)}',
              style: AppTextStyles.bodyMuted,
            ),
          ],
          const SizedBox(height: 10),
          Text(
            order.pickupAddress,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.body,
          ),
          const SizedBox(height: 2),
          Text(
            '→ ${order.dropoffAddress}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.bodyMuted,
          ),
          const SizedBox(height: 10),
          Text(
            AppFormatters.currency(order.payoutAmount),
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  (String, Color) _statusLabel(String status) {
    if (status.contains('deliver') || status.contains('complet'))
      return ('Delivered', AppColors.success);
    if (status.contains('cancel')) return ('Cancelled', AppColors.error);
    return ('In progress', AppColors.warning);
  }
}

class _HistoryMessage extends StatelessWidget {
  const _HistoryMessage({required this.text, this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMuted,
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
