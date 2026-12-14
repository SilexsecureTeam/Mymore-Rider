import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/bordered_back_header.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/route_metrics.dart';
import '../../core/widgets/section_card.dart';
import '../../data/models/order.dart';
import '../../data/providers.dart';
import 'delivery_flow_controller.dart';

/// Every order still waiting for a rider, so the rider can look them all over
/// and choose which one to accept instead of being handed only the newest.
class AvailableOrdersScreen extends ConsumerStatefulWidget {
  const AvailableOrdersScreen({super.key});

  @override
  ConsumerState<AvailableOrdersScreen> createState() =>
      _AvailableOrdersScreenState();
}

class _AvailableOrdersScreenState extends ConsumerState<AvailableOrdersScreen> {
  List<DeliveryOrder> _orders = const [];
  bool _loading = true;
  String? _error;
  String? _acceptingId;
  Timer? _refreshTimer;

  // Held from initState: `ref` can't be read while the widget is unmounting.
  late final DeliveryFlowController _flow;

  @override
  void initState() {
    super.initState();
    _flow = ref.read(deliveryFlowControllerProvider.notifier);
    _flow.setBrowsingOrders(true);
    _load();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _load(silent: true),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _flow.setBrowsingOrders(false);
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (_acceptingId != null) return;
    if (!silent) setState(() => _loading = true);
    try {
      final orders = await ref
          .read(orderRepositoryProvider)
          .fetchAvailableOrders();
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted && !silent) setState(() => _error = e.message);
    } catch (_) {
      if (mounted && !silent) {
        setState(() => _error = 'Could not load orders. Please try again.');
      }
    } finally {
      if (mounted && _loading) setState(() => _loading = false);
    }
  }

  Future<void> _accept(DeliveryOrder order) async {
    if (_acceptingId != null) return;
    setState(() => _acceptingId = order.id);
    final failure = await _flow.acceptFromList(order);
    if (!mounted) return;
    setState(() => _acceptingId = null);
    if (failure == null) {
      context.goNamed('home');
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(failure)));
    _load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final busyWithDelivery = ref.watch(
      deliveryFlowControllerProvider.select(
        (s) => s.stage != DeliveryStage.idle,
      ),
    );
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          const BorderedBackHeader(title: 'Pending Orders'),
          if (busyWithDelivery)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.warningBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'You have a delivery in progress. Finish it before accepting another order.',
                style: TextStyle(
                  color: AppColors.warning,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: _body(busyWithDelivery),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(bool busyWithDelivery) {
    if (_loading && _orders.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _orders.isEmpty) {
      return _Message(text: _error!, actionLabel: 'Try again', onAction: _load);
    }
    if (_orders.isEmpty) {
      return _Message(
        text: 'No pending orders right now. Pull down to refresh.',
        actionLabel: 'Refresh',
        onAction: _load,
      );
    }
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
      itemCount: _orders.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, i) {
        if (i == 0) {
          return Text(
            '${_orders.length} order${_orders.length == 1 ? '' : 's'} waiting for a rider',
            style: AppTextStyles.bodyMuted,
          );
        }
        final order = _orders[i - 1];
        return _OrderTile(
          order: order,
          accepting: _acceptingId == order.id,
          canAccept: !busyWithDelivery && _acceptingId == null,
          onAccept: () => _accept(order),
        );
      },
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.text,
    required this.actionLabel,
    required this.onAction,
  });

  final String text;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    // Scrollable so pull-to-refresh still works on an empty list.
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(32),
      children: [
        const SizedBox(height: 80),
        Text(text, textAlign: TextAlign.center, style: AppTextStyles.body),
        const SizedBox(height: 12),
        TextButton(onPressed: onAction, child: Text(actionLabel)),
      ],
    );
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({
    required this.order,
    required this.accepting,
    required this.canAccept,
    required this.onAccept,
  });

  final DeliveryOrder order;
  final bool accepting;
  final bool canAccept;
  final VoidCallback onAccept;

  String get _paymentLabel => order.isPaid
      ? 'Paid'
      : order.isCashOrder
      ? 'Cash at pickup'
      : 'Awaiting transfer';

  String? get _age {
    final created = order.createdAt;
    if (created == null) return null;
    final diff = DateTime.now().difference(created);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} hr ago';
    return AppFormatters.date(created);
  }

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ORDER #${order.id}', style: AppTextStyles.label),
                    if (_age != null)
                      Text(_age!, style: AppTextStyles.bodyMuted),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    AppFormatters.currency(order.amountDue),
                    style: AppTextStyles.h3.copyWith(color: AppColors.primary),
                  ),
                  Text(
                    'You earn ${AppFormatters.currency(order.payoutAmount)}',
                    style: AppTextStyles.bodyMuted,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Stop(
            icon: Icons.radio_button_checked,
            color: AppColors.textPrimary,
            text: order.pickupAddress,
          ),
          const SizedBox(height: 8),
          _Stop(
            icon: Icons.location_on,
            color: AppColors.error,
            text: order.dropoffAddress,
          ),
          const SizedBox(height: 12),
          RouteMetrics(
            order: order,
            builder: (context, distance, time) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _Chip(Icons.route_outlined, distance),
                _Chip(Icons.schedule_outlined, time),
                _Chip(Icons.payments_outlined, _paymentLabel),
              ],
            ),
          ),
          const SizedBox(height: 14),
          PrimaryButton(
            label: 'Accept Order',
            loading: accepting,
            enabled: canAccept,
            onPressed: onAccept,
          ),
        ],
      ),
    );
  }
}

class _Stop extends StatelessWidget {
  const _Stop({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text.isEmpty ? '—' : text, style: AppTextStyles.body),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Text(label, style: AppTextStyles.body.copyWith(fontSize: 12.5)),
        ],
      ),
    );
  }
}
