import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/route_metrics.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/success_check_icon.dart';
import '../../../data/models/order.dart';
import 'order_info_rows.dart';

/// Shown right after the rider taps "Accept Order" — a brief confirmation
/// before they're taken into live pickup navigation.
class RideConfirmedCard extends StatelessWidget {
  const RideConfirmedCard({
    super.key,
    required this.order,
    required this.onPickupDetails,
  });

  final DeliveryOrder order;
  final VoidCallback onPickupDetails;

  @override
  Widget build(BuildContext context) {
    return CollapsibleBottomSheetCard(
      title: 'Ride Confirmed · slide down to see the map',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Incoming Order', style: AppTextStyles.h3),
              Text(
                AppFormatters.currency(order.amountDue),
                style: AppTextStyles.h3,
              ),
            ],
          ),
          const SizedBox(height: 14),
          RouteMetrics(
            order: order,
            builder: (context, distance, time) => Row(
              children: [
                Expanded(
                  child: InfoChip(
                    icon: Icons.route_outlined,
                    label: 'Distance',
                    value: distance,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InfoChip(
                    icon: Icons.schedule_outlined,
                    label: 'Est. Time',
                    value: time,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          LocationRow(
            icon: Icons.storefront_outlined,
            iconColor: AppColors.textPrimary,
            label: order.pickupLabel.toUpperCase(),
            value: order.pickupAddress,
            note: order.pickupMerchant,
          ),
          const SizedBox(height: 12),
          LocationRow(
            icon: Icons.location_on,
            iconColor: AppColors.error,
            label: order.dropoffLabel.toUpperCase(),
            value: order.dropoffAddress,
            note: order.dropoffNote,
          ),
          const SizedBox(height: 20),
          const Center(
            child: Column(
              children: [
                SuccessCheckIcon(size: 60),
                SizedBox(height: 12),
                Text('Ride Confirmed', style: AppTextStyles.h3),
              ],
            ),
          ),
          const SizedBox(height: 20),
          PrimaryButton(label: 'Pickup Details', onPressed: onPickupDetails),
        ],
      ),
    );
  }
}
