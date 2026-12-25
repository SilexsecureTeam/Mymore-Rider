import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../theme/app_colors.dart';

/// Real, interactive map using OpenStreetMap tiles via `flutter_map` — no API
/// key or billing account required, so it renders immediately. Swap for
/// [LiveMapView] (Google Maps) once real Maps SDK keys are configured; see
/// [AppConfig.useGoogleMaps].
class OsmMapView extends StatelessWidget {
  const OsmMapView({
    super.key,
    required this.center,
    this.riderPosition,
    this.destination,
    this.showRoute = false,
    this.routePoints,
  });

  final LatLng center;
  final LatLng? riderPosition;
  final LatLng? destination;
  final bool showRoute;
  final List<LatLng>? routePoints;

  @override
  Widget build(BuildContext context) {
    return FlutterMap(
      options: MapOptions(
        initialCenter: center,
        initialZoom: 15,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.mymoreexpress.rider',
          maxZoom: 19,
        ),
        if (showRoute && riderPosition != null && destination != null)
          PolylineLayer(
            polylines: [
              Polyline(
                points: routePoints ?? [riderPosition!, destination!],
                color: AppColors.mapRouteAhead,
                strokeWidth: 4,
              ),
            ],
          ),
        MarkerLayer(
          markers: [
            if (riderPosition != null)
              Marker(
                point: riderPosition!,
                width: 40,
                height: 40,
                child: const _PulsingPin(
                  color: AppColors.primary,
                  icon: Icons.navigation,
                ),
              ),
            if (showRoute && destination != null)
              Marker(
                point: destination!,
                width: 32,
                height: 32,
                child: const _PulsingPin(
                  color: AppColors.textPrimary,
                  icon: Icons.flag,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _PulsingPin extends StatelessWidget {
  const _PulsingPin({required this.color, required this.icon});

  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: 18),
    );
  }
}
