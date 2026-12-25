import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/order.dart';
import '../location/directions_service.dart';
import '../utils/formatters.dart';

/// Distance and drive time for an order's pickup → drop-off, from Google
/// Directions — the same lookup that draws the route. The server's own
/// distance (and an `eta_minutes`, if it ever sends one) is only a stand-in
/// while Google answers or if it can't.
class RouteMetrics extends ConsumerWidget {
  const RouteMetrics({super.key, required this.order, required this.builder});

  final DeliveryOrder order;
  final Widget Function(BuildContext context, String distance, String time)
  builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final from = order.pickupLatLng;
    final to = order.dropoffLatLng;
    final known =
        !(from.latitude == 0 && from.longitude == 0) &&
        !(to.latitude == 0 && to.longitude == 0);
    final route = known
        ? ref.watch(
            routeProvider((
              originLat: from.latitude,
              originLng: from.longitude,
              destLat: to.latitude,
              destLng: to.longitude,
            )),
          )
        : null;

    final info = route?.valueOrNull;
    final distance = AppFormatters.km(info?.distanceKm ?? order.distanceKm);
    final time = info != null
        ? AppFormatters.minutes(info.durationMinutes)
        : (route?.isLoading ?? false)
        ? '…'
        : AppFormatters.minutes(order.etaMinutes);
    return builder(context, distance, time);
  }
}
