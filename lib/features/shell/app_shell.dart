import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/router/app_router.dart';
import '../../core/push/order_links.dart';
import '../../core/theme/app_colors.dart';
import '../../data/providers.dart';
import '../auth/auth_controller.dart';
import '../home/availability_controller.dart';
import '../location/location_tracker.dart';
import '../orders/delivery_flow_controller.dart';

/// Extra bottom clearance tab screens should reserve so their content never
/// sits underneath the floating nav bar. Generous on purpose: the nav's own
/// height (~64) plus its bottom margin (16) plus the device safe-area inset
/// (up to ~40 on notched phones) already eats ~120 before any breathing room.
const double kFloatingNavClearance = 150;

/// GPS pushes to `POST /location` only make sense while the rider is
/// online or actively working a delivery — never while idle and offline.
final _shouldTrackLocationProvider = Provider<bool>((ref) {
  final available = ref.watch(availabilityControllerProvider);
  final stage = ref.watch(
    deliveryFlowControllerProvider.select((s) => s.stage),
  );
  return available || stage != DeliveryStage.idle;
});

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  Timer? _onlineTimer;

  /// The backend skips FCM for riders with `push_opt_in` false (the default
  /// for new accounts), so a rider who allowed notifications on the phone
  /// would still get nothing outside the app. Turn it on server-side.
  Future<void> _enablePushOptIn() async {
    final rider = ref.read(authControllerProvider).session?.rider;
    if (rider == null || rider.pushOptIn) return;
    try {
      final settings = await FirebaseMessaging.instance
          .getNotificationSettings();
      if (settings.authorizationStatus != AuthorizationStatus.authorized &&
          settings.authorizationStatus != AuthorizationStatus.provisional) {
        return;
      }
    } catch (_) {
      return;
    }
    await ref
        .read(authControllerProvider.notifier)
        .updateNotificationPreferences(pushOptIn: true);
  }

  @override
  void dispose() {
    _onlineTimer?.cancel();
    ref.read(locationTrackerProvider).stop();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // Foreground-only location tracking, started/stopped as availability or
    // delivery-stage change — see LocationTracker (never requests
    // ACCESS_BACKGROUND_LOCATION). `listenManual` (unlike `ref.listen`,
    // which only works inside `build`) supports `fireImmediately` so the
    // initial state is applied without waiting for the first change.
    ref.listenManual<DeliveryFlowState>(deliveryFlowControllerProvider, (
      previous,
      next,
    ) {
      if (previous?.order != null &&
          next.order == null &&
          next.notice != null) {
        ref.read(appRouterProvider).goNamed('home');
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(next.notice!),
                duration: const Duration(seconds: 8),
              ),
            );
          }
        });
      }
    });
    ref.listenManual<bool>(_shouldTrackLocationProvider, (
      previous,
      shouldTrack,
    ) {
      final tracker = ref.read(locationTrackerProvider);
      if (shouldTrack) {
        tracker.start();
      } else {
        tracker.stop();
      }
    }, fireImmediately: true);
    Future.microtask(() {
      _enablePushOptIn();
      ref.read(availabilityControllerProvider.notifier).ensureOnline();
      _onlineTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        ref.read(availabilityControllerProvider.notifier).ensureOnline();
      });
      final flow = ref.read(deliveryFlowControllerProvider.notifier);
      flow.resumeActiveOrder();
      flow.watchForAssignments();

      final pending = ref.read(pendingOrderLinkProvider);
      if (pending != null) {
        ref.read(pendingOrderLinkProvider.notifier).state = null;
        openResolvedLink(
          router: ref.read(appRouterProvider),
          orders: ref.read(orderRepositoryProvider),
          flow: flow,
          link: pending,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // An in-progress delivery takes over the Home tab with a full-width
    // bottom sheet (matches the mockups) — the nav bar only shows once that
    // tab is idle again, so the two never overlap.
    final onHomeTab = widget.navigationShell.currentIndex == 0;
    final deliveryIdle =
        ref.watch(deliveryFlowControllerProvider).stage == DeliveryStage.idle;
    final showNav = !onHomeTab || deliveryIdle;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final rider = ref.watch(authControllerProvider).session?.rider;
    final pendingApproval = rider != null && !rider.approved;

    return Scaffold(
      extendBody: true,
      body: Column(
        children: [
          if (pendingApproval) const _PendingApprovalBanner(),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(child: widget.navigationShell),
                if (showNav)
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: bottomInset + 16,
                    child: _FloatingNavBar(
                      navigationShell: widget.navigationShell,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown across every tab whenever the signed-in rider's account hasn't
/// been approved by an admin yet — confirmed live that `/availability` and
/// `/orders/available` both 403 with "Your account is pending approval"
/// until then, so this exists to surface that state proactively instead of
/// only the moment the rider tries to go online.
class _PendingApprovalBanner extends StatelessWidget {
  const _PendingApprovalBanner();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Container(
        width: double.infinity,
        color: AppColors.warningBg,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            const Icon(
              Icons.hourglass_top_rounded,
              color: AppColors.warning,
              size: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                "Account pending approval — you'll be notified once it's reviewed.",
                style: TextStyle(
                  color: AppColors.warning,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FloatingNavBar extends StatelessWidget {
  const _FloatingNavBar({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _NavItem(
            icon: Icons.home_outlined,
            activeIcon: Icons.home,
            label: 'Home',
            selected: navigationShell.currentIndex == 0,
            onTap: () => navigationShell.goBranch(0),
          ),
          _NavItem(
            icon: Icons.account_balance_wallet_outlined,
            activeIcon: Icons.account_balance_wallet,
            label: 'Wallet',
            selected: navigationShell.currentIndex == 1,
            onTap: () => navigationShell.goBranch(1),
          ),
          _NavItem(
            icon: Icons.person_outline,
            activeIcon: Icons.person,
            label: 'Profile',
            selected: navigationShell.currentIndex == 2,
            onTap: () => navigationShell.goBranch(2),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : AppColors.textSecondary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(selected ? activeIcon : icon, color: color, size: 24),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
