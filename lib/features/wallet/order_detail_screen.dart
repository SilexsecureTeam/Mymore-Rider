import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/section_card.dart';
import '../../core/widgets/status_pill.dart';
import '../../data/models/wallet.dart';

class OrderDetailScreen extends StatelessWidget {
  const OrderDetailScreen({super.key, required this.ride});

  final RideSummary ride;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('View Order')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(ride.orderId, style: AppTextStyles.h3),
                    StatusPill(
                      label: ride.completed ? 'Completed' : 'Pending',
                      tone: ride.completed
                          ? StatusTone.success
                          : StatusTone.warning,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${AppFormatters.time(ride.time)} · ${AppFormatters.km(ride.distanceKm)}',
                  style: AppTextStyles.bodyMuted,
                ),
                const SizedBox(height: 18),
                const Text('Amount', style: AppTextStyles.label),
                const SizedBox(height: 4),
                Text(
                  AppFormatters.currency(ride.amount),
                  style: AppTextStyles.amountLarge,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _DetailRow(
                  icon: Icons.storefront_outlined,
                  iconColor: AppColors.textPrimary,
                  label: 'PICKUP LOCATION',
                  value: ride.pickupAddress,
                ),
                const SizedBox(height: 14),
                _DetailRow(
                  icon: Icons.location_on,
                  iconColor: AppColors.error,
                  label: 'DROP-OFF LOCATION',
                  value: ride.dropoffAddress,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _DetailRow(
                  icon: Icons.person_outline,
                  iconColor: AppColors.textPrimary,
                  label: 'CUSTOMER',
                  value: ride.customerName,
                ),
                const SizedBox(height: 14),
                _DetailRow(
                  icon: Icons.payments_outlined,
                  iconColor: AppColors.textPrimary,
                  label: 'PAYMENT METHOD',
                  value: ride.paymentMethodLabel,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: iconColor),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppTextStyles.label),
              const SizedBox(height: 2),
              Text(value, style: AppTextStyles.body),
            ],
          ),
        ),
      ],
    );
  }
}
