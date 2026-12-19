import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_colors.dart';
import '../../core/push/push_service.dart';
import '../../core/widgets/map_canvas.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/rider_avatar.dart';
import '../../data/models/order.dart';
import '../auth/auth_controller.dart';
import '../notifications/notifications_providers.dart';
import '../location/location_tracker.dart';
import '../orders/delivery_flow_controller.dart';
import '../orders/widgets/collect_payment_card.dart';
import '../orders/widgets/incoming_order_card.dart';
import '../orders/widgets/ongoing_delivery_card.dart';
import '../orders/widgets/pickup_card.dart';
import '../orders/widgets/ride_confirmed_card.dart';
import 'availability_controller.dart';
import 'widgets/new_delivery_banner.dart';
import 'widgets/pending_orders_banner.dart';
import 'widgets/todays_summary_card.dart';

class HomeMapScreen extends ConsumerWidget {
  const HomeMapScreen({super.key});

  static const _lagosCenter = LatLng(
    6.5244,
    3.3792,
  ); // Lagos, NG — placeholder until live GPS is wired up

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flow = ref.watch(deliveryFlowControllerProvider);
    final controller = ref.read(deliveryFlowControllerProvider.notifier);
    final rider = ref.watch(authControllerProvider).session?.rider;
    final liveRiderPosition = ref.watch(riderLivePositionProvider);

    ref.listen<DeliveryFlowState>(deliveryFlowControllerProvider, (
      previous,
      next,
    ) {
      if (next.stage == DeliveryStage.incomingOrder &&
          next.order != null &&
          (previous?.order?.id != next.order!.id ||
              previous?.stage != next.stage)) {
        ref.read(pushServiceProvider).announceBooking(next.order!.id);
      }
      if (previous?.stage != next.stage) {
        if (next.stage == DeliveryStage.verifyingPackage) {
          context.push('/order/verify-package');
        } else if (next.stage == DeliveryStage.confirmingDeliveryPhoto) {
          context.push('/order/delivery-photo');
        }
      }
      if (next.notice != null && next.order != null) {
        HapticFeedback.heavyImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.notice!),
            duration: const Duration(seconds: 6),
          ),
        );
      }
      if (next.error != null && next.error != previous?.error) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(next.error!)));
      }
    });

    final order = flow.order;
    final onRoute =
        flow.stage == DeliveryStage.movingToPickup ||
        flow.stage == DeliveryStage.arrivedAtPickup ||
        flow.stage == DeliveryStage.rideStarted;

    // Where the rider is heading now, for turn-by-turn in Google Maps.
    final heading = switch (flow.stage) {
      DeliveryStage.rideConfirmed ||
      DeliveryStage.movingToPickup => order?.pickupLatLng,
      DeliveryStage.rideStarted => order?.dropoffLatLng,
      _ => null,
    };
    final navigateTo =
        heading == null || (heading.latitude == 0 && heading.longitude == 0)
        ? null
        : heading;

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            // The shell's IndexedStack keeps this tab mounted while Wallet /
            // Profile (or a root route) is showing; tickers are disabled for
            // it then. A hidden-but-live native Google Map getting torn down
            // mid-navigation (e.g. logout from Profile) blacks out the screen
            // on iOS, so only mount the map while this tab is actually live.
            child: TickerMode.valuesOf(context).enabled
                ? MapCanvas(
                    center:
                        liveRiderPosition ??
                        order?.pickupLatLng ??
                        _lagosCenter,
                    // Falls back to the order's pickup point only when a real
                    // GPS fix isn't available yet (permission pending,
                    // simulator with no location set, etc.).
                    riderPosition: liveRiderPosition ?? order?.pickupLatLng,
                    destination: flow.stage == DeliveryStage.rideStarted
                        ? order?.dropoffLatLng
                        : order?.pickupLatLng,
                    showRoute: onRoute,
                  )
                : const ColoredBox(color: Color(0xFFEDEDED)),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    RiderAvatar(
                      initials: rider?.initials ?? '?',
                      onTap: () => context.goNamed('profile'),
                    ),
                    const Spacer(),
                    const _AvailabilityToggle(),
                    const SizedBox(width: 8),
                    _RoundIconButton(
                      icon: Icons.notifications_outlined,
                      badgeCount: ref
                          .watch(unreadNotificationCountProvider)
                          .value,
                      onTap: () => context
                          .push('/notifications')
                          .then(
                            (_) =>
                                ref.invalidate(unreadNotificationCountProvider),
                          ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  16,
                  16,
                  // SafeArea already adds the device inset, so only the nav
                  // bar's own height plus a small gap is needed here.
                  flow.stage == DeliveryStage.idle ? 96 : 16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (navigateTo != null) ...[
                      _NavigateButton(destination: navigateTo),
                      const SizedBox(height: 10),
                    ],
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.sizeOf(context).height * 0.6,
                      ),
                      child: SingleChildScrollView(
                        child: _BottomContent(
                          flow: flow,
                          order: order,
                          controller: controller,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavigateButton extends StatelessWidget {
  const _NavigateButton({required this.destination});

  final LatLng destination;

  Future<void> _open(BuildContext context) async {
    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '${destination.latitude},${destination.longitude}',
      'travelmode': 'driving',
      'dir_action': 'navigate',
    });
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Couldn't open Google Maps.")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.extended(
      heroTag: 'navigate',
      backgroundColor: AppColors.primary,
      foregroundColor: AppColors.surface,
      onPressed: () => _open(context),
      icon: const Icon(Icons.directions),
      label: const Text('Navigate'),
    );
  }
}

class _BottomContent extends StatelessWidget {
  const _BottomContent({
    required this.flow,
    required this.order,
    required this.controller,
  });

  final DeliveryFlowState flow;
  final DeliveryOrder? order;
  final DeliveryFlowController controller;

  @override
  Widget build(BuildContext context) {
    switch (flow.stage) {
      case DeliveryStage.idle:
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NewDeliveryBanner(onTap: controller.requestNewOrder),
            const SizedBox(height: 10),
            PendingOrdersBanner(onTap: () => context.push('/orders/available')),
            const SizedBox(height: 12),
            const TodaysSummaryCard(),
          ],
        );
      case DeliveryStage.incomingOrder:
        return IncomingOrderCard(
          order: order!,
          onDecline: controller.decline,
          onAccept: controller.accept,
        );
      case DeliveryStage.rideConfirmed:
        return RideConfirmedCard(
          order: order!,
          onPickupDetails: controller.beginPickupNavigation,
        );
      case DeliveryStage.movingToPickup:
        return PickupCard(
          order: order!,
          arrived: false,
          paymentCleared: flow.paymentCleared,
          onCashReceived: controller.confirmCashAtPickup,
          onPrimaryAction: controller.arrivedAtPickup,
        );
      case DeliveryStage.arrivedAtPickup:
        return PickupCard(
          order: order!,
          arrived: true,
          paymentCleared: flow.paymentCleared,
          onCashReceived: controller.confirmCashAtPickup,
          onPrimaryAction: controller.startVerifyingPackage,
        );
      case DeliveryStage.rideStarted:
        return OngoingDeliveryCard(
          order: order!,
          onArrivedAtDelivery: controller.arrivedAtDropoff,
          awaitingStart:
              flow.awaitingStart && !order!.status.contains('transit'),
          starting: flow.busy,
          onStartDelivery: controller.startDelivery,
        );
      case DeliveryStage.collectingPayment:
        return CollectPaymentCard(order: order!);
      // A rider who backs out of a photo screen must be able to get back in;
      // these used to render nothing, leaving them stuck on an empty home.
      case DeliveryStage.verifyingPackage:
        return _ResumeCard(
          title: 'Package photo pending',
          message: 'Take a photo of the package to start the ride.',
          actionLabel: 'Continue',
          onAction: () => context.push('/order/verify-package'),
        );
      case DeliveryStage.confirmingDeliveryPhoto:
        return _ResumeCard(
          title: 'Delivery not finished',
          message: 'Take the drop-off photo and enter the delivery code.',
          actionLabel: 'Continue',
          onAction: () => context.push('/order/delivery-photo'),
        );
      case DeliveryStage.delivered:
        return _ResumeCard(
          title: 'Delivery complete',
          message: 'Nice work. You are ready for the next one.',
          actionLabel: 'Back to dashboard',
          onAction: controller.goToDashboard,
        );
    }
  }
}

class _AvailabilityToggle extends ConsumerWidget {
  const _AvailabilityToggle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final available = ref.watch(availabilityControllerProvider);
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      elevation: 1,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: available
            ? null
            : () => ref
                  .read(availabilityControllerProvider.notifier)
                  .ensureOnline(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: available
                      ? AppColors.success
                      : AppColors.textSecondary,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                available ? 'Online' : 'Connecting…',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: available
                      ? AppColors.success
                      : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.icon,
    required this.onTap,
    this.badgeCount,
  });

  final IconData icon;
  final VoidCallback? onTap;

  /// A small red dot shows when this is non-null and greater than zero —
  /// `null` (still loading, or the count failed to fetch) shows nothing.
  final int? badgeCount;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: AppColors.surface,
          shape: const CircleBorder(),
          elevation: 1,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Icon(icon, size: 20, color: AppColors.textPrimary),
            ),
          ),
        ),
        if ((badgeCount ?? 0) > 0)
          Positioned(
            top: -2,
            right: -2,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: AppColors.error,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.surface, width: 1.5),
              ),
            ),
          ),
      ],
    );
  }
}

class _ResumeCard extends StatelessWidget {
  const _ResumeCard({
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F000000),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            message,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          PrimaryButton(label: actionLabel, onPressed: onAction),
        ],
      ),
    );
  }
}
