import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/section_card.dart';
import '../auth/auth_controller.dart';
import '../wallet/wallet_providers.dart';

class PerformanceInsightsScreen extends ConsumerWidget {
  const PerformanceInsightsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rider = ref.watch(authControllerProvider).session?.rider;
    final summary = ref.watch(walletSummaryProvider);

    if (rider == null) return const SizedBox.shrink();

    return Scaffold(
      appBar: AppBar(title: const Text('Performance Insights')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  icon: Icons.local_shipping_outlined,
                  label: 'TOTAL DELIVERIES',
                  value: '${rider.totalDeliveries}',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MetricCard(
                  icon: Icons.star,
                  label: 'AVG RATING',
                  value: '${rider.rating} / 5',
                  iconColor: AppColors.warning,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Today', style: AppTextStyles.h3),
          const SizedBox(height: 10),
          summary.when(
            data: (data) => Row(
              children: [
                Expanded(
                  child: _MetricCard(
                    icon: Icons.payments_outlined,
                    label: 'EARNINGS',
                    value: AppFormatters.currency(data.todaysEarnings),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _MetricCard(
                    icon: Icons.check_circle_outline,
                    label: 'COMPLETED TRIPS',
                    value: '${data.todaysCompletedTrips} trips',
                  ),
                ),
              ],
            ),
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: LinearProgressIndicator(),
            ),
            error: (e, st) => const Text(
              'Could not load stats',
              style: AppTextStyles.bodyMuted,
            ),
          ),
          const SizedBox(height: 16),
          const Text('Reliability', style: AppTextStyles.h3),
          const SizedBox(height: 10),
          const Row(
            children: [
              Expanded(
                child: _MetricCard(
                  icon: Icons.task_alt,
                  label: 'ACCEPTANCE RATE',
                  value: '98%',
                  iconColor: AppColors.success,
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: _MetricCard(
                  icon: Icons.timer_outlined,
                  label: 'ON-TIME RATE',
                  value: '96%',
                  iconColor: AppColors.success,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    this.iconColor = AppColors.primary,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: iconColor),
          const SizedBox(height: 8),
          Text(label, style: AppTextStyles.label),
          const SizedBox(height: 2),
          Text(value, style: AppTextStyles.h3),
        ],
      ),
    );
  }
}
