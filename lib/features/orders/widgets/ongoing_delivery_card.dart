import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/section_card.dart';
import '../../../data/models/order.dart';
import 'customer_contact_row.dart';

class OngoingDeliveryCard extends StatelessWidget {
  const OngoingDeliveryCard({
    super.key,
    required this.order,
    required this.onArrivedAtDelivery,
    this.awaitingStart = false,
    this.starting = false,
    this.onStartDelivery,
  });

  final DeliveryOrder order;
  final VoidCallback onArrivedAtDelivery;
  final bool awaitingStart;
  final bool starting;
  final VoidCallback? onStartDelivery;

  @override
  Widget build(BuildContext context) {
    return CollapsibleBottomSheetCard(
      title: 'Ongoing Delivery · slide down to see the map',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            awaitingStart
                ? 'Package picked up. Tap Start delivery when you set off.'
                : 'Moving to Drop-off',
            style: AppTextStyles.bodyMuted,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Text('Order number', style: AppTextStyles.body),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(order.parcelCode, style: AppTextStyles.body),
              ),
            ],
          ),
          const SizedBox(height: 14),
          CustomerContactRow(
            name: order.senderName,
            phone: order.senderPhone,
            roleLabel: 'Sender',
            order: order,
          ),
          const SizedBox(height: 16),
          CustomerContactRow(
            name: order.customerName,
            phone: order.customerPhone,
            roleLabel: 'Receiver',
            order: order,
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.location_on, size: 18, color: AppColors.error),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.dropoffLabel.toUpperCase(),
                      style: AppTextStyles.label,
                    ),
                    const SizedBox(height: 2),
                    Text(order.dropoffAddress, style: AppTextStyles.body),
                    Text(
                      order.dropoffNote,
                      style: AppTextStyles.bodyMuted.copyWith(
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (awaitingStart)
            PrimaryButton(
              label: 'Start delivery',
              loading: starting,
              onPressed: starting ? null : onStartDelivery,
            )
          else
            PrimaryButton(
              label: 'Confirm delivery · enter customer code',
              onPressed: onArrivedAtDelivery,
            ),
        ],
      ),
    );
  }
}
