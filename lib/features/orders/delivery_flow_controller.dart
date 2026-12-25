import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import '../../core/network/api_exception.dart';
import '../../core/push/push_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/order.dart';
import '../../data/models/virtual_account.dart';
import '../../data/providers.dart';
import '../home/availability_controller.dart';
import '../auth/auth_controller.dart';

enum DeliveryStage {
  idle,
  incomingOrder,
  rideConfirmed,
  movingToPickup,
  arrivedAtPickup,
  verifyingPackage,
  rideStarted,
  collectingPayment,
  confirmingDeliveryPhoto,
  delivered,
}

enum PaymentTab { cash, transfer }

enum PaymentStatus {
  idle,
  checking,
  pending,
  confirmed,
  awaitingAdmin,
  adminConfirmed,
}

class DeliveryFlowState {
  const DeliveryFlowState({
    this.stage = DeliveryStage.idle,
    this.order,
    this.paymentTab = PaymentTab.cash,
    this.paymentStatus = PaymentStatus.idle,
    this.deliveryPhotoPath,
    this.virtualAccount,
    this.error,
    this.photoUploadUnavailable = false,
    this.busy = false,
    this.cashReceived = false,
    this.awaitingStart = false,
    this.notice,
  });

  final DeliveryStage stage;
  final DeliveryOrder? order;
  final PaymentTab paymentTab;
  final PaymentStatus paymentStatus;
  final String? deliveryPhotoPath;
  final VirtualAccount? virtualAccount;

  /// Transient error surfaced from the last repository call (e.g. a
  /// network hiccup on accept/pickup/cancel) — screens can listen for
  /// changes and show a SnackBar, then it's cleared on the next action.
  final String? error;

  /// Set when `uploadPhoto`/`verifyPackagePhoto` hit the documented gap
  /// (no photo endpoint exists yet) so the delivery-photo screens can show
  /// a "not available yet" note instead of implying the photo was saved.
  final bool photoUploadUnavailable;

  /// True while an accept/pickup/cancel call is in flight, so UI can
  /// disable buttons and avoid duplicate taps.
  final bool busy;

  /// The rider confirmed taking the customer's cash at pickup.
  final bool cashReceived;

  /// Picked up, but the rider hasn't tapped "Start delivery" yet. Keeping the
  /// two steps apart lets the customer see "Rider is with package".
  final bool awaitingStart;

  /// One-off good news for the UI to show (e.g. payment confirmed).
  final String? notice;

  /// Pickup (and the package photo) is only allowed once the customer has
  /// paid: online/transfer confirmed on the server, cash in hand, or a
  /// rider-initiated transfer the admin has confirmed.
  bool get paymentCleared =>
      (order?.isPaid ?? false) ||
      cashReceived ||
      paymentStatus == PaymentStatus.adminConfirmed;

  DeliveryFlowState copyWith({
    DeliveryStage? stage,
    DeliveryOrder? order,
    PaymentTab? paymentTab,
    PaymentStatus? paymentStatus,
    String? deliveryPhotoPath,
    VirtualAccount? virtualAccount,
    String? error,
    bool clearError = false,
    bool? photoUploadUnavailable,
    bool? busy,
    bool? cashReceived,
    bool? awaitingStart,
    String? notice,
  }) {
    return DeliveryFlowState(
      stage: stage ?? this.stage,
      order: order ?? this.order,
      paymentTab: paymentTab ?? this.paymentTab,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      deliveryPhotoPath: deliveryPhotoPath ?? this.deliveryPhotoPath,
      virtualAccount: virtualAccount ?? this.virtualAccount,
      error: clearError ? null : (error ?? this.error),
      photoUploadUnavailable:
          photoUploadUnavailable ?? this.photoUploadUnavailable,
      busy: busy ?? this.busy,
      cashReceived: cashReceived ?? this.cashReceived,
      awaitingStart: awaitingStart ?? this.awaitingStart,
      notice: notice,
    );
  }
}

/// Drives the entire accept → pickup → verify → deliver → collect payment
/// sequence from the mockups as a single state machine, so every screen just
/// renders `state.stage` instead of screens pushing each other ad hoc.
///
/// Network calls here are deliberately "best effort" once the rider has
/// physically committed to a step (e.g. they already have the package in
/// hand at [packageVerified]) — a transient network failure surfaces an
/// [DeliveryFlowState.error] for the UI to show, but never strands the
/// rider mid-delivery with no way forward.
class DeliveryFlowController extends StateNotifier<DeliveryFlowState> {
  DeliveryFlowController(this._ref) : super(const DeliveryFlowState()) {
    // Announced here rather than from a widget so the alert still fires
    // while the app is in the background (kept alive by the location
    // foreground service). announceBooking de-dupes per order.
    addListener((s) {
      final order = s.order;
      if (s.stage == DeliveryStage.incomingOrder && order != null) {
        _ref.read(pushServiceProvider).announceBooking(order.id);
      }
    }, fireImmediately: false);
  }

  final Ref _ref;
  Timer? _transferTimer;
  Timer? _assignmentTimer;
  Timer? _paymentTimer;
  bool _checkingAssignment = false;

  /// True while the pending-orders list is on screen: the rider is choosing
  /// for themselves, so don't also pop an offer over the map behind it.
  bool _browsingOrders = false;

  /// Orders the rider declined on this device, so the assignment poll
  /// doesn't keep putting the same offer back on screen.
  final Set<String> _declinedOrderIds = {};

  @override
  void dispose() {
    _transferTimer?.cancel();
    _assignmentTimer?.cancel();
    _paymentTimer?.cancel();
    super.dispose();
  }

  Future<void> requestNewOrder() async {
    state = state.copyWith(clearError: true, busy: true);
    try {
      final order = await _ref.read(orderRepositoryProvider).fetchNextOrder();
      if (order == null) {
        state = state.copyWith(
          busy: false,
          error: 'No orders available right now.',
        );
        return;
      }
      state = DeliveryFlowState(
        stage: DeliveryStage.incomingOrder,
        order: order,
      );
    } catch (e) {
      state = state.copyWith(busy: false, error: _friendlyError(e));
    }
  }

  /// Picks an in-progress order back up after an app restart, landing on
  /// the stage that matches its server status. Silent on failure — the
  /// rider can still request orders normally.
  /// Dashboard assignments don't reach the app any other way yet, so check
  /// for one periodically while the rider has nothing on.
  void watchForAssignments() {
    _assignmentTimer?.cancel();
    _assignmentTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (_checkingAssignment) return;
      _checkingAssignment = true;
      try {
        // Only refresh orders that this rider has actually accepted — never
        // refresh an incomingOrder offer (assigned_rider_id is still null on
        // the server), because fetchOrder returns 403 for unassigned orders,
        // which immediately triggers _releaseOrder and causes an infinite
        // offer→release→offer flicker loop.
        final isAccepted =
            state.order != null &&
            state.stage != DeliveryStage.delivered &&
            state.stage != DeliveryStage.incomingOrder;
        if (isAccepted) {
          await refreshActiveOrder();
        } else {
          await resumeActiveOrder();
          if (state.stage == DeliveryStage.idle) await _offerAvailableOrder();
        }
      } finally {
        _checkingAssignment = false;
      }
    });
  }

  /// While online and free, put the newest open order on screen so the rider
  /// can accept or decline it without having to tap "New Delivery".
  Future<void> _offerAvailableOrder() async {
    if (_browsingOrders) return;
    if (!_ref.read(availabilityControllerProvider)) return;
    try {
      final order = await _ref.read(orderRepositoryProvider).fetchNextOrder();
      if (order == null || state.stage != DeliveryStage.idle) return;
      if (_declinedOrderIds.contains(order.id)) return;
      state = DeliveryFlowState(
        stage: DeliveryStage.incomingOrder,
        order: order,
      );
    } catch (_) {}
  }

  /// A tapped notification never interrupts a delivery already under way;
  /// it only fetches a new job when the rider is free.
  void openFromNotification(String? status) {
    final s = (status ?? '').toLowerCase();
    final isNewJob =
        s.isEmpty ||
        s == 'pending' ||
        s.contains('new') ||
        s.contains('available');
    if (state.stage != DeliveryStage.idle) {
      unawaited(refreshActiveOrder());
      return;
    }
    if (isNewJob) {
      requestNewOrder();
    } else {
      resumeActiveOrder();
    }
  }

  Future<void> resumeActiveOrder() async {
    if (state.stage != DeliveryStage.idle) return;
    try {
      final order = await _ref.read(orderRepositoryProvider).fetchActiveOrder();
      if (order == null || state.stage != DeliveryStage.idle) return;
      if (order.assignedRiderId != _ref.read(currentRiderIdProvider)) return;
      if (_declinedOrderIds.contains(order.id)) return;
      final s = order.status.toLowerCase();
      // An order assigned from the dashboard but not yet accepted is shown as
      // an incoming order so the rider can accept or decline it.
      final stage = (s.contains('picked') || s.contains('transit'))
          ? DeliveryStage.rideStarted
          : (s.contains('assign') && !s.contains('accept'))
          ? DeliveryStage.incomingOrder
          : DeliveryStage.rideConfirmed;
      // A cash order already past pickup means the rider took the cash then.
      final pastPickup = stage == DeliveryStage.rideStarted;
      state = DeliveryFlowState(
        stage: stage,
        order: order,
        cashReceived: pastPickup && order.isCashOrder && !order.isPaid,
        awaitingStart: s.contains('picked'),
      );
      if (!pastPickup && stage != DeliveryStage.incomingOrder) _watchPayment();
    } catch (_) {}
  }

  void setBrowsingOrders(bool browsing) => _browsingOrders = browsing;

  /// Accepts an order picked from the pending-orders list. Returns `null` on
  /// success, otherwise the reason it failed (already taken, offline, …) and
  /// leaves the flow idle so the rider can pick another.
  Future<String?> acceptFromList(DeliveryOrder order) async {
    if (state.busy || state.stage != DeliveryStage.idle) {
      return 'Finish your current delivery before accepting another.';
    }
    _declinedOrderIds.remove(order.id);
    state = DeliveryFlowState(stage: DeliveryStage.incomingOrder, order: order);
    await accept();
    if (state.stage == DeliveryStage.rideConfirmed) return null;
    final reason = state.error ?? 'Could not accept this order.';
    state = const DeliveryFlowState();
    return reason;
  }

  void decline() {
    final id = state.order?.id;
    if (id != null) _declinedOrderIds.add(id);
    state = const DeliveryFlowState();
  }

  Future<void> accept() async {
    final order = state.order;
    if (order == null || state.busy) return;
    state = state.copyWith(clearError: true, busy: true);
    try {
      final repo = _ref.read(orderRepositoryProvider);
      final riderId = _ref.read(currentRiderIdProvider);
      // Only skip POST /accept when the order is already *accepted*. An order
      // that is merely `assigned` (auto/admin-assigned) still needs the
      // accept call — skipping it left the server in `assigned`, so the
      // customer never saw "Rider is on their way".
      final alreadyOwned =
          order.isAssignedTo(riderId) &&
          order.status.toLowerCase() == 'accepted';
      Object? acceptFailure;
      if (!alreadyOwned) {
        try {
          await repo.acceptOrder(order.id);
        } catch (e) {
          final msg = e.toString().toLowerCase();
          if (!msg.contains('already')) rethrow;
          acceptFailure = e;
        }
      }
      final fresh = await repo.fetchOrder(order.id);
      // "Already assigned/taken" is only fine when the order is ours (e.g.
      // an admin assigned it to this rider). If someone else owns it, fail.
      if (acceptFailure != null && !fresh.isAssignedTo(riderId)) {
        throw acceptFailure;
      }
      state = state.copyWith(order: fresh);
      state = state.copyWith(stage: DeliveryStage.rideConfirmed, busy: false);
      _watchPayment();
    } catch (e) {
      state = state.copyWith(busy: false, error: _friendlyError(e));
    }
  }

  void beginPickupNavigation() {
    state = state.copyWith(stage: DeliveryStage.movingToPickup);
  }

  void arrivedAtPickup() {
    state = state.copyWith(stage: DeliveryStage.arrivedAtPickup);
  }

  void startVerifyingPackage() {
    if (!state.paymentCleared) {
      state = state.copyWith(
        error: 'Wait for the payment to be confirmed before pickup.',
      );
      return;
    }
    state = state.copyWith(stage: DeliveryStage.verifyingPackage);
  }

  /// Rider took the customer's cash at pickup.
  void confirmCashAtPickup() {
    state = state.copyWith(cashReceived: true, clearError: true);
  }

  /// Observe ownership and terminal state even after payment and pickup.
  Future<bool> refreshActiveOrder() async {
    final current = state.order;
    if (current == null) return false;
    try {
      final fresh = await _ref
          .read(orderRepositoryProvider)
          .fetchOrder(current.id);
      if (!mounted || state.order?.id != current.id) return false;
      final riderId = _ref.read(currentRiderIdProvider);
      final assignedElsewhere =
          fresh.assignedRiderId != null && fresh.assignedRiderId != riderId;
      final assignmentRemoved =
          current.assignedRiderId != null && fresh.assignedRiderId == null;
      if (assignedElsewhere || assignmentRemoved) {
        _releaseOrder(
          'This booking was reassigned or unassigned by dispatch. It is no longer your delivery.',
        );
        return false;
      }
      if (const {'cancelled', 'canceled'}.contains(fresh.status)) {
        _releaseOrder('This booking was cancelled.');
        return false;
      }
      if (fresh.status == 'delivered') {
        _releaseOrder('This booking has already been completed.');
        return false;
      }
      state = state.copyWith(
        order: fresh,
        notice: !current.isPaid && fresh.isPaid ? 'Payment confirmed.' : null,
      );
      return true;
    } catch (e) {
      if (!mounted || state.order?.id != current.id) return false;
      final status = e is DioException
          ? e.response?.statusCode
          : e is ServerException
          ? e.statusCode
          : null;
      if (status == 403 || status == 404) {
        _releaseOrder(
          'This booking is no longer accessible. Dispatch may have reassigned or removed it.',
        );
      } else {
        state = state.copyWith(
          error:
              'Could not refresh this booking. Check your connection before continuing.',
        );
      }
      return false;
    }
  }

  void _releaseOrder(String message) {
    _paymentTimer?.cancel();
    _transferTimer?.cancel();
    state = DeliveryFlowState(notice: message);
  }

  void _watchPayment() {
    // The assignment watcher now refreshes ownership and payment at every stage.
  }

  /// Uploads the pickup photo. Returns false when the upload failed, so the
  /// photo is never silently lost: the rider stays on the verification screen
  /// and can retry. In-transit is sent later, by [startDelivery].
  Future<bool> packageVerified(Uint8List photo) async {
    final order = state.order;
    if (order == null || state.busy) return false;
    if (!await refreshActiveOrder() || state.order?.id != order.id) {
      return false;
    }
    state = state.copyWith(clearError: true, busy: true);
    final repo = _ref.read(orderRepositoryProvider);
    try {
      await repo.markPickedUp(order.id, photo: photo);
      if (!mounted || state.order?.id != order.id) return false;
    } catch (e) {
      state = state.copyWith(error: _friendlyError(e), busy: false);
      return false;
    }
    state = state.copyWith(
      stage: DeliveryStage.rideStarted,
      awaitingStart: true,
      busy: false,
    );
    return true;
  }

  /// The rider sets off for the drop-off. On failure the button stays, so
  /// they can retry.
  Future<void> startDelivery() async {
    final order = state.order;
    if (order == null || state.busy || !state.awaitingStart) return;
    state = state.copyWith(clearError: true, busy: true);
    try {
      await _ref.read(orderRepositoryProvider).markInTransit(order.id);
      if (!mounted || state.order?.id != order.id) return;
      state = state.copyWith(awaitingStart: false, busy: false);
      await refreshActiveOrder();
    } catch (e) {
      if (!mounted || state.order?.id != order.id) return;
      state = state.copyWith(error: _friendlyError(e), busy: false);
    }
  }

  /// Payment is settled before pickup now, so there's nothing to collect at
  /// the drop-off — go straight to the delivery photo and code.
  void arrivedAtDropoff() {
    state = state.copyWith(stage: DeliveryStage.confirmingDeliveryPhoto);
  }

  void setPaymentTab(PaymentTab tab) {
    state = state.copyWith(paymentTab: tab, paymentStatus: PaymentStatus.idle);
  }

  Future<void> confirmCashPayment() async {
    final order = state.order;
    if (order == null) return;
    state = state.copyWith(paymentStatus: PaymentStatus.checking);
    final success = await _ref
        .read(orderRepositoryProvider)
        .submitCashPayment(order.id);
    state = state.copyWith(
      paymentStatus: success ? PaymentStatus.confirmed : PaymentStatus.pending,
    );
  }

  Future<void> confirmTransfer() async {
    final order = state.order;
    if (order == null) return;
    state = state.copyWith(
      clearError: true,
      paymentStatus: PaymentStatus.awaitingAdmin,
    );
    try {
      final account = await _ref
          .read(paymentRepositoryProvider)
          .requestVirtualAccount(order);
      state = state.copyWith(virtualAccount: account);
      if (account.isPaid) {
        state = state.copyWith(paymentStatus: PaymentStatus.adminConfirmed);
        return;
      }
      _watchTransfer(account.paymentId, order.id);
    } catch (e) {
      state = state.copyWith(
        paymentStatus: PaymentStatus.pending,
        error: _friendlyError(e),
      );
    }
  }

  void _watchTransfer(String paymentId, String orderId) {
    _transferTimer?.cancel();
    _transferTimer = Timer.periodic(const Duration(seconds: 5), (timer) async {
      if (state.paymentStatus != PaymentStatus.awaitingAdmin) {
        timer.cancel();
        return;
      }
      try {
        final account = await _ref
            .read(paymentRepositoryProvider)
            .fetchStatus(paymentId, orderId: orderId);
        if (!account.isPaid) return;
        timer.cancel();
        state = state.copyWith(
          virtualAccount: account,
          paymentStatus: PaymentStatus.adminConfirmed,
        );
      } catch (_) {}
    });
  }

  void endRide() {
    state = state.copyWith(stage: DeliveryStage.confirmingDeliveryPhoto);
  }

  Future<void> submitDeliveryPhoto(
    Uint8List photo,
    String confirmationCode,
  ) async {
    final order = state.order;
    if (order == null || state.busy) return;
    if (!RegExp(r'^\d{4}$').hasMatch(confirmationCode)) {
      state = state.copyWith(
        error: 'Enter the customer’s four-digit delivery code.',
      );
      return;
    }
    if (!await refreshActiveOrder() || state.order?.id != order.id) return;
    state = state.copyWith(clearError: true, busy: true);

    try {
      await _ref
          .read(orderRepositoryProvider)
          .completeDelivery(
            order.id,
            photo: photo,
            confirmationCode: confirmationCode,
            cashCollected:
                state.cashReceived ||
                (state.paymentTab == PaymentTab.cash &&
                    state.paymentStatus == PaymentStatus.confirmed),
          );
      if (!mounted || state.order?.id != order.id) return;
      state = state.copyWith(stage: DeliveryStage.delivered, busy: false);
    } catch (e) {
      state = state.copyWith(busy: false, error: _friendlyError(e));
    }
  }

  Future<void> cancelActiveOrder(String reason) async {
    final order = state.order;
    if (order == null) return;
    state = state.copyWith(clearError: true, busy: true);
    try {
      await _ref.read(orderRepositoryProvider).cancelOrder(order.id, reason);
      state = const DeliveryFlowState();
    } catch (e) {
      state = state.copyWith(busy: false, error: _friendlyError(e));
    }
  }

  void goToDashboard() {
    _transferTimer?.cancel();
    _paymentTimer?.cancel();
    state = const DeliveryFlowState();
  }

  String _friendlyError(Object e) {
    if (e is UnimplementedError) {
      return e.message?.toString() ?? 'Not available yet';
    }
    if (e is ApiException) return e.message;
    if (e is DioException) {
      final inner = e.error;
      if (inner is ApiException) return inner.message;
      final data = e.response?.data;
      if (data is Map && data['message'] is String) {
        return data['message'] as String;
      }
      return 'Something went wrong. Please try again.';
    }
    return 'Something went wrong. Please try again.';
  }
}

final deliveryFlowControllerProvider =
    StateNotifierProvider<DeliveryFlowController, DeliveryFlowState>((ref) {
      return DeliveryFlowController(ref);
    });

final currentRiderIdProvider = Provider<String?>(
  (ref) => ref.watch(authControllerProvider).session?.rider.id,
);
