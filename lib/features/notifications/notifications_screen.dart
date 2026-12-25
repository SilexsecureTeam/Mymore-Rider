import '../orders/delivery_flow_controller.dart';
import '../../core/router/app_router.dart';
import '../../core/push/order_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/section_card.dart';
import '../../data/models/notification_item.dart';
import '../../data/providers.dart';
import '../home/widgets/todays_summary_card.dart';
import 'notifications_providers.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          TextButton(
            onPressed: () async {
              await ref.read(notificationRepositoryProvider).markAllRead();
              ref.invalidate(notificationsProvider);
              ref.invalidate(unreadNotificationCountProvider);
            },
            child: const Text('Mark all read'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(notificationsProvider);
          await ref.read(notificationsProvider.future);
        },
        child: notifications.when(
          data: (items) => ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (items.isEmpty)
                const SectionCard(
                  child: Text(
                    'No notifications yet.',
                    style: AppTextStyles.bodyMuted,
                  ),
                )
              else
                ...items.map((item) => _NotificationTile(item: item)),
              const SizedBox(height: 16),
              const TodaysSummaryCard(),
            ],
          ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, st) => ListView(
            children: const [
              SizedBox(height: 80),
              Center(
                child: Text(
                  'Could not load notifications',
                  style: AppTextStyles.bodyMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationTile extends ConsumerWidget {
  const _NotificationTile({required this.item});

  final NotificationItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SectionCard(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        // Read notifications stay tappable; they used to go dead once read.
        onTap: () async {
          if (item.orderId != null) {
            openOrderLink(
              ref.read(appRouterProvider),
              ref.read(deliveryFlowControllerProvider.notifier),
              status: item.status,
            );
          }
          if (!item.read) {
            await ref.read(notificationRepositoryProvider).markRead(item.id);
            ref.invalidate(notificationsProvider);
            ref.invalidate(unreadNotificationCountProvider);
          }
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: item.read
                        ? AppColors.textSecondary
                        : AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.local_shipping,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(item.title, style: AppTextStyles.h3)),
                Text(
                  DateFormat('h:mm a').format(item.createdAt.toLocal()),
                  style: AppTextStyles.bodyMuted,
                ),
              ],
            ),
            if (item.body.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(item.body, style: AppTextStyles.body),
            ],
            if (!item.read) ...[
              const SizedBox(height: 8),
              const Align(
                alignment: Alignment.centerRight,
                child: Text('Tap to mark as read', style: AppTextStyles.label),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
