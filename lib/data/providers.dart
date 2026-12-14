import '../support/support_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/config/app_config.dart';
import '../core/network/api_client.dart';
import '../core/security/secure_storage_service.dart';
import 'repositories/auth_repository.dart';
import 'repositories/call_repository.dart';
import 'repositories/http_auth_repository.dart';
import 'repositories/http_call_repository.dart';
import 'repositories/http_notification_repository.dart';
import 'repositories/http_order_repository.dart';
import 'repositories/http_wallet_repository.dart';
import 'repositories/http_withdrawal_repository.dart';
import 'repositories/notification_repository.dart';
import 'repositories/http_payment_repository.dart';
import 'repositories/order_repository.dart';
import 'repositories/payment_repository.dart';
import 'repositories/wallet_repository.dart';
import 'repositories/withdrawal_repository.dart';
import '../features/auth/auth_controller.dart';

/// Single swap point: every repository below is bound to its HTTP-backed
/// implementation, wired through the shared [apiClientProvider]. Nothing
/// downstream (screens/controllers) needs to change to point at a
/// different backend — just edit the bindings in this file.
final secureStorageProvider = Provider<SecureStorageService>(
  (ref) => SecureStorageService(),
);

final apiClientProvider = Provider<Dio>((ref) {
  return buildApiClient(
    baseUrl: AppConfig.apiBaseUrl,
    readToken: () => ref.read(secureStorageProvider).readAccessToken(),
    // A 401 means the token is already dead server-side — force-clear the
    // local session without calling `/logout` again.
    onUnauthorized: () =>
        ref.read(authControllerProvider.notifier).forceLogout(),
  );
});

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => HttpAuthRepository(ref.watch(apiClientProvider)),
);

final orderRepositoryProvider = Provider<OrderRepository>(
  (ref) => HttpOrderRepository(ref.watch(apiClientProvider)),
);

final walletRepositoryProvider = Provider<WalletRepository>(
  (ref) => HttpWalletRepository(ref.watch(apiClientProvider)),
);

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => HttpNotificationRepository(ref.watch(apiClientProvider)),
);

final withdrawalRepositoryProvider = Provider<WithdrawalRepository>(
  (ref) => HttpWithdrawalRepository(ref.watch(apiClientProvider)),
);

final alatPayClientProvider = Provider<Dio>((ref) {
  // Authenticate as the signed-in rider. No shared service secret ships in the app.
  final dio = buildApiClient(
    baseUrl: AppConfig.alatPayServiceUrl,
    readToken: () => ref.read(secureStorageProvider).readAccessToken(),
    onUnauthorized: () =>
        ref.read(authControllerProvider.notifier).forceLogout(),
  );
  dio.options.followRedirects = false;
  ref.onDispose(dio.close);
  return dio;
});

final paymentRepositoryProvider = Provider<PaymentRepository>(
  (ref) => HttpPaymentRepository(ref.watch(alatPayClientProvider)),
);

final callRepositoryProvider = Provider<CallRepository>(
  (ref) => HttpCallRepository(ref.watch(apiClientProvider)),
);

final supportRepositoryProvider = Provider.autoDispose<SupportRepository>((
  ref,
) {
  ref.watch(
    authControllerProvider.select((state) => state.session?.accessToken),
  );
  return SupportRepository(ref.watch(apiClientProvider), 'rider');
});
