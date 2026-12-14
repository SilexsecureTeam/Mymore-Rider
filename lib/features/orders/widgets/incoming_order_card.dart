import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/route_metrics.dart';
import '../../../core/widgets/section_card.dart';
import '../../../data/models/order.dart';
import 'order_info_rows.dart';

class IncomingOrderCard extends StatelessWidget {
  const IncomingOrderCard({
    super.key,
    required this.order,
    required this.onDecline,
    required this.onAccept,
  });

  final DeliveryOrder order;
  final VoidCallback onDecline;
  final VoidCallback onAccept;

  @override
  Widget build(BuildContext context) {
    return CollapsibleBottomSheetCard(
      title: 'Incoming Order · slide down to see the map',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Sender: ${order.senderName} · ${order.senderPhone}'),
          Text('Receiver: ${order.customerName} · ${order.customerPhone}'),
          Text('Your earnings: ${AppFormatters.currency(order.payoutAmount)}'),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('ORDER #${order.id}', style: AppTextStyles.h3),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text('Total Fare', style: AppTextStyles.label),
                  Text(
                    AppFormatters.currency(order.amountDue),
                    style: AppTextStyles.h2.copyWith(color: AppColors.primary),
                  ),
                ],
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
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: 'Decline',
                  dark: true,
                  onPressed: onDecline,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PrimaryButton(
                  label: 'Accept Order',
                  onPressed: onAccept,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
