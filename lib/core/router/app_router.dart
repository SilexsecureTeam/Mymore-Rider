import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/auth_controller.dart';
import '../../features/calls/chat_screen.dart';
import '../../features/calls/in_call_screen.dart';
import '../../features/auth/change_password_screen.dart';
import '../../features/auth/forgot_password_screen.dart';
import '../../features/auth/identity_verified_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/password_updated_screen.dart';
import '../../features/auth/set_new_password_screen.dart';
import '../../features/auth/verify_reset_code_screen.dart';
import '../../features/home/home_map_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/orders/available_orders_screen.dart';
import '../../features/orders/confirm_delivery_photo_screen.dart';
import '../../features/orders/package_delivered_screen.dart';
import '../../features/orders/package_verification_screen.dart';
import '../../features/profile/performance_insights_screen.dart';
import '../../features/profile/personal_details_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/profile/support_help_screen.dart';
import '../../features/shell/app_shell.dart';
import '../../features/wallet/order_detail_screen.dart';
import '../../features/wallet/wallet_screen.dart';
import '../../features/wallet/withdrawal_screen.dart';
import '../../data/models/order.dart';
import '../../data/models/wallet.dart';
import 'splash_screen.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _shellNavigatorKey = GlobalKey<NavigatorState>();

class _AuthRefreshNotifier extends ChangeNotifier {
  _AuthRefreshNotifier(Ref ref) {
    ref.listen<AuthState>(authControllerProvider, (previous, next) {
      if (previous?.status != next.status) {
        notifyListeners();
      }
    });
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefreshNotifier(ref);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final loc = state.matchedLocation;

      if (auth.status == AuthStatus.unknown) {
        return loc == '/splash' ? null : '/splash';
      }
      if (auth.status == AuthStatus.unauthenticated) {
        const allowedLoggedOut = {
          '/login',
          '/forgot-password',
          '/forgot-password/verify',
          '/forgot-password/reset',
        };
        return allowedLoggedOut.contains(loc) ? null : '/login';
      }

      // authenticated — change-password/password-updated are now reached
      // on demand from Profile, not forced right after login. '/identity-verified'
      // is a one-time welcome screen login navigates to explicitly, so it isn't
      // force-redirected away like splash/login are.
      const preHomeOnly = {'/splash', '/login'};
      if (preHomeOnly.contains(loc)) return '/home';
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/forgot-password/verify',
        builder: (context, state) {
          final extra = (state.extra as Map?) ?? const {};
          return VerifyResetCodeScreen(
            email: (extra['email'] as String?) ?? '',
          );
        },
      ),
      GoRoute(
        path: '/forgot-password/reset',
        builder: (context, state) {
          final extra = (state.extra as Map?) ?? const {};
          return SetNewPasswordScreen(
            email: (extra['email'] as String?) ?? '',
            resetToken: (extra['resetToken'] as String?) ?? '',
          );
        },
      ),
      GoRoute(
        path: '/change-password',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ChangePasswordScreen(),
      ),
      GoRoute(
        path: '/password-updated',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const PasswordUpdatedScreen(),
      ),
      GoRoute(
        path: '/identity-verified',
        builder: (context, state) => const IdentityVerifiedScreen(),
      ),
      GoRoute(
        path: '/notifications',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/orders/available',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AvailableOrdersScreen(),
      ),
      GoRoute(
        path: '/order/verify-package',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const PackageVerificationScreen(),
      ),
      GoRoute(
        path: '/order/delivery-photo',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ConfirmDeliveryPhotoScreen(),
      ),
      GoRoute(
        path: '/order/delivered',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const PackageDeliveredScreen(),
      ),
      GoRoute(
        path: '/order-detail',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) =>
            OrderDetailScreen(ride: state.extra as RideSummary),
      ),
      GoRoute(
        path: '/order/call',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) =>
            InCallScreen(order: state.extra as DeliveryOrder),
      ),
      GoRoute(
        path: '/order/chat',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) =>
            ChatScreen(order: state.extra as DeliveryOrder),
      ),
      GoRoute(
        path: '/wallet/withdraw',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const WithdrawalScreen(),
      ),
      GoRoute(
        path: '/profile/personal-details',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const PersonalDetailsScreen(),
      ),
      GoRoute(
        path: '/profile/performance-insights',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const PerformanceInsightsScreen(),
      ),
      GoRoute(
        path: '/profile/support',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SupportHelpScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            navigatorKey: _shellNavigatorKey,
            routes: [
              GoRoute(
                path: '/home',
                name: 'home',
                builder: (context, state) => const HomeMapScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/wallet',
                name: 'wallet',
                builder: (context, state) => const WalletScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                name: 'profile',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
