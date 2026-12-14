import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/section_card.dart';
import '../../../data/models/order.dart';
import '../../../data/models/virtual_account.dart';
import '../delivery_flow_controller.dart';
import 'customer_contact_row.dart';

class PickupCard extends StatelessWidget {
  const PickupCard({
    super.key,
    required this.order,
    required this.arrived,
    required this.onPrimaryAction,
    this.paymentCleared = true,
    this.onCashReceived,
  });

  final DeliveryOrder order;

  /// Whether the rider has already marked "Arrived at Pickup".
  final bool arrived;
  final VoidCallback onPrimaryAction;

  /// Customer's payment is confirmed (or cash is in hand); pickup is locked
  /// until then.
  final bool paymentCleared;
  final VoidCallback? onCashReceived;

  @override
  Widget build(BuildContext context) {
    return CollapsibleBottomSheetCard(
      title: 'Pickup Details',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            arrived ? 'Arrived at pickup' : 'Moving to Pickup',
            style: AppTextStyles.bodyMuted,
          ),
          const SizedBox(height: 14),
          CustomerContactRow(
            name: order.senderName,
            phone: order.senderPhone,
            roleLabel: 'Sender',
            order: order,
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.storefront_outlined,
                size: 18,
                color: AppColors.textPrimary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.pickupLabel.toUpperCase(),
                      style: AppTextStyles.label,
                    ),
                    const SizedBox(height: 2),
                    Text(order.pickupAddress, style: AppTextStyles.body),
                    Text(order.pickupMerchant, style: AppTextStyles.bodyMuted),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _PaymentStatus(
            order: order,
            cleared: paymentCleared,
            onCashReceived: onCashReceived,
          ),
          const SizedBox(height: 18),
          PrimaryButton(
            label: arrived ? 'Verify Package' : 'Arrived at Pickup',
            onPressed: arrived && !paymentCleared ? null : onPrimaryAction,
          ),
        ],
      ),
    );
  }
}

class _PaymentStatus extends ConsumerWidget {
  const _PaymentStatus({
    required this.order,
    required this.cleared,
    this.onCashReceived,
  });

  final DeliveryOrder order;
  final bool cleared;
  final VoidCallback? onCashReceived;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final amount = AppFormatters.currency(order.amountDue);

    if (cleared) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.success),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.check_circle, color: AppColors.success, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Payment confirmed · $amount',
                style: AppTextStyles.body,
              ),
            ),
          ],
        ),
      );
    }

    if (!order.isCashOrder) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Waiting for payment confirmation ($amount). You can pick up once it is confirmed.',
                style: AppTextStyles.bodyMuted,
              ),
            ),
          ],
        ),
      );
    }

    final flow = ref.watch(deliveryFlowControllerProvider);
    final notifier = ref.read(deliveryFlowControllerProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Text(
              'Payment pending!',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            SizedBox(width: 6),
            Icon(Icons.info_outline, size: 15, color: AppColors.warning),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Collect Payment', style: AppTextStyles.h3),
              const SizedBox(height: 16),
              const Text('Total Amount Due', style: AppTextStyles.bodyMuted),
              const SizedBox(height: 2),
              Text(amount, style: AppTextStyles.amountLarge),
              const SizedBox(height: 4),
              Text('ORDER #${order.parcelCode}', style: AppTextStyles.label),
              const SizedBox(height: 16),
              const Text('Payment Method', style: AppTextStyles.label),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _PaymentMethodPill(
                      icon: Icons.payments_outlined,
                      label: 'Cash Collected',
                      selected: flow.paymentTab == PaymentTab.cash,
                      onTap: () => notifier.setPaymentTab(PaymentTab.cash),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _PaymentMethodPill(
                      icon: Icons.account_balance_outlined,
                      label: 'Transfer Confirmed',
                      selected: flow.paymentTab == PaymentTab.transfer,
                      onTap: () => notifier.setPaymentTab(PaymentTab.transfer),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (flow.paymentTab == PaymentTab.cash)
                _CashConfirmSection(amount: amount, onConfirm: onCashReceived)
              else
                _TransferConfirmSection(
                  status: flow.paymentStatus,
                  account: flow.virtualAccount,
                  onConfirm: notifier.confirmTransfer,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PaymentMethodPill extends StatelessWidget {
  const _PaymentMethodPill({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            decoration: BoxDecoration(
              color: selected ? AppColors.primary : AppColors.surface,
              border: Border.all(
                color: selected ? AppColors.primary : AppColors.border,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: selected
                      ? AppColors.textOnPrimary
                      : AppColors.textSecondary,
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body.copyWith(
                    fontWeight: FontWeight.w600,
                    color: selected
                        ? AppColors.textOnPrimary
                        : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          if (selected)
            Positioned(
              top: -6,
              right: -6,
              child: Container(
                padding: const EdgeInsets.all(1),
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle,
                  size: 16,
                  color: AppColors.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CashConfirmSection extends StatelessWidget {
  const _CashConfirmSection({required this.amount, this.onConfirm});

  final String amount;
  final VoidCallback? onConfirm;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, size: 14, color: AppColors.textSecondary),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                'Please ensure you have physically received the cash before confirming this transaction.',
                style: AppTextStyles.bodyMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        PrimaryButton(label: 'Confirm Cash Payment', onPressed: onConfirm),
      ],
    );
  }
}

class _TransferConfirmSection extends StatelessWidget {
  const _TransferConfirmSection({
    required this.status,
    required this.account,
    required this.onConfirm,
  });

  final PaymentStatus status;
  final VirtualAccount? account;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    if (status == PaymentStatus.awaitingAdmin) {
      final account = this.account;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (account != null) ...[
            Text(
              '${account.bankName} · ${account.accountNumber}',
              style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
            ),
            Text(account.accountName, style: AppTextStyles.bodyMuted),
            const SizedBox(height: 10),
          ],
          const Row(
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Waiting for the transfer to be confirmed…',
                  style: AppTextStyles.bodyMuted,
                ),
              ),
            ],
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, size: 14, color: AppColors.textSecondary),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                'Confirm only once you have verified the transfer landed in your account.',
                style: AppTextStyles.bodyMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        PrimaryButton(label: 'Confirm Transfer', onPressed: onConfirm),
      ],
    );
  }
}
