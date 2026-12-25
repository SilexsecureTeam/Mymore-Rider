import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:mymore_rider/core/location/directions_service.dart';
import 'package:mymore_rider/data/models/order.dart';
import 'package:mymore_rider/features/orders/widgets/incoming_order_card.dart';

DeliveryOrder _order({Map<String, dynamic> extra = const {}}) =>
    DeliveryOrder.fromJson({
      'id': 7,
      'status': 'pending',
      'pickup_address': 'Ikeja',
      'dropoff_address': 'Lekki',
      'pickup_lat': 6.60,
      'pickup_lng': 3.35,
      'dropoff_lat': 6.45,
      'dropoff_lng': 3.47,
      'price': 2500,
      'rider_earning': 1800,
      'distance_km': 4.2,
      ...extra,
    });

Widget _app(Widget child) => ProviderScope(
  overrides: [
    routeProvider.overrideWith(
      (ref, query) async => const RouteResult(
        points: <LatLng>[],
        distanceKm: 4.4,
        durationMinutes: 11,
      ),
    ),
  ],
  child: MaterialApp(
    home: Scaffold(body: SingleChildScrollView(child: child)),
  ),
);

void main() {
  test('the order model no longer guesses a drive time from the distance', () {
    // Used to be 4.2 km at 40 km/h = 6 min.
    expect(_order().etaMinutes, 0);
    expect(_order(extra: {'eta_minutes': 9}).etaMinutes, 9);
  });

  testWidgets('incoming order shows Google distance and drive time', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        IncomingOrderCard(
          order: _order(),
          onDecline: () {},
          onAccept: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('4.4 km'), findsOneWidget);
    expect(find.text('11 min'), findsOneWidget);
    expect(find.text('6 min'), findsNothing);
  });

  testWidgets('incoming order slides down so the whole map is visible', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        IncomingOrderCard(
          order: _order(),
          onDecline: () {},
          onAccept: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Accept Order'), findsOneWidget);

    await tester.tap(find.textContaining('Incoming Order'));
    await tester.pumpAndSettle();
    expect(find.text('Accept Order'), findsNothing);

    await tester.tap(find.textContaining('Incoming Order'));
    await tester.pumpAndSettle();
    expect(find.text('Accept Order'), findsOneWidget);
  });
}
