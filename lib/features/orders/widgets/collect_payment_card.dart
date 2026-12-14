import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/order.dart';
import '../delivery_flow_controller.dart';

class CollectPaymentCard extends ConsumerWidget {
  const CollectPaymentCard({super.key, required this.order});
  final DeliveryOrder order;
  @override
  Widget build(
    BuildContext context,
    WidgetRef ref,
  ) => CollapsibleBottomSheetCard(
    title: 'Collect Payment · slide down to see the map',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Total fare: ${AppFormatters.currency(order.amountDue)}'),
        const SizedBox(height: 12),
        if (order.isPaid)
          const Text('Payment received')
        else if (order.isCashOrder)
          PrimaryButton(
            label: 'Cash received',
            onPressed: () {
              ref
                  .read(deliveryFlowControllerProvider.notifier)
                  .confirmCashAtPickup();
            },
          )
        else
          const Text(
            'Waiting for payment confirmation from the server. Transfers are confirmed by the payment provider or admin.',
          ),
      ],
    ),
  );
}
