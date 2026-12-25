import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/section_card.dart';
import '../../core/widgets/success_check_icon.dart';
import 'delivery_flow_controller.dart';

class PackageDeliveredScreen extends ConsumerWidget {
  const PackageDeliveredScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flow = ref.watch(deliveryFlowControllerProvider);
    final order = flow.order;
    final now = DateTime.now();

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Spacer(),
              const SuccessCheckIcon(),
              const SizedBox(height: 18),
              const Text('Package Delivered', style: AppTextStyles.h1),
              const SizedBox(height: 24),
              if (order != null)
                SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'DELIVERY DETAILS',
                        style: AppTextStyles.label,
                      ),
                      const SizedBox(height: 8),
                      Text(order.dropoffAddress, style: AppTextStyles.body),
                      const SizedBox(height: 6),
                      Text(
                        'Delivered at ${AppFormatters.time(now)}',
                        style: AppTextStyles.bodyMuted,
                      ),
                    ],
                  ),
                ),
              if (flow.photoUploadUnavailable) ...[
                const SizedBox(height: 12),
                const Text(
                  'Note: delivery photo upload isn\'t available yet — your delivery was still recorded.',
                  style: AppTextStyles.bodyMuted,
                  textAlign: TextAlign.center,
                ),
              ],
              const Spacer(),
              PrimaryButton(
                label: 'Go to Dashboard',
                onPressed: () {
                  ref
                      .read(deliveryFlowControllerProvider.notifier)
                      .goToDashboard();
                  context.go('/home');
                },
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}
