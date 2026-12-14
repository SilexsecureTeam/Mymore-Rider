import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;
import 'package:latlong2/latlong.dart';
import '../config/app_config.dart';
import '../location/directions_service.dart';
import 'live_map_view.dart';
import 'osm_map_view.dart';

/// Renders the real Google Map when [AppConfig.useGoogleMaps] is on and
/// native keys are configured, otherwise renders a real OpenStreetMap map
/// via `flutter_map` — no API key needed, so it always shows real map tiles.
class MapCanvas extends ConsumerWidget {
  const MapCanvas({
    super.key,
    required this.center,
    this.riderPosition,
    this.destination,
    this.showRoute = false,
  });

  final LatLng center;
  final LatLng? riderPosition;
  final LatLng? destination;
  final bool showRoute;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roadRoute =
        (showRoute && riderPosition != null && destination != null)
        ? ref
              .watch(
                // Rounded to ~100 m so the route is re-fetched as the rider
                // progresses, not on every one-second GPS tick.
                routeProvider((
                  originLat: _round(riderPosition!.latitude),
                  originLng: _round(riderPosition!.longitude),
                  destLat: destination!.latitude,
                  destLng: destination!.longitude,
                )),
              )
              .valueOrNull
              ?.points
        : null;

    if (AppConfig.useGoogleMaps) {
      return LiveMapView(
        center: gmaps.LatLng(center.latitude, center.longitude),
        riderPosition: riderPosition == null
            ? null
            : gmaps.LatLng(riderPosition!.latitude, riderPosition!.longitude),
        destination: destination == null
            ? null
            : gmaps.LatLng(destination!.latitude, destination!.longitude),
        routePoints: roadRoute != null
            ? roadRoute
                  .map((p) => gmaps.LatLng(p.latitude, p.longitude))
                  .toList()
            : (showRoute && riderPosition != null && destination != null)
            ? [
                gmaps.LatLng(riderPosition!.latitude, riderPosition!.longitude),
                gmaps.LatLng(destination!.latitude, destination!.longitude),
              ]
            : null,
        navigating: showRoute,
      );
    }
    return OsmMapView(
      center: center,
      riderPosition: riderPosition,
      destination: destination,
      showRoute: showRoute,
      routePoints: roadRoute,
    );
  }
}

double _round(double v) => (v * 1000).roundToDouble() / 1000;
