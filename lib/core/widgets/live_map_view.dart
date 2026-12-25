import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../theme/app_colors.dart';

/// Real `GoogleMap` that keeps the camera on the rider as they move. While
/// [navigating], the view is zoomed in, tilted and turned to the direction
/// of travel. Dragging the map pauses following until Re-center is tapped.
class LiveMapView extends StatefulWidget {
  const LiveMapView({
    super.key,
    required this.center,
    this.riderPosition,
    this.destination,
    this.routePoints,
    this.navigating = false,
  });

  final LatLng center;
  final LatLng? riderPosition;
  final LatLng? destination;
  final List<LatLng>? routePoints;
  final bool navigating;

  @override
  State<LiveMapView> createState() => _LiveMapViewState();
}

class _LiveMapViewState extends State<LiveMapView> {
  GoogleMapController? _controller;
  bool _following = true;
  double _bearing = 0;
  LatLng? _lastForBearing;

  @override
  void didUpdateWidget(LiveMapView old) {
    super.didUpdateWidget(old);
    if (widget.navigating != old.navigating) _following = true;
    final rider = widget.riderPosition;
    if (rider != null && rider != old.riderPosition) {
      _updateBearing(rider);
      if (_following) _moveCamera();
    }
  }

  void _updateBearing(LatLng rider) {
    final last = _lastForBearing;
    if (last == null) {
      _lastForBearing = rider;
      return;
    }
    // Ignore GPS jitter: only turn the map after a real move (~8 m).
    if (_distanceMeters(last, rider) < 8) return;
    _bearing = _bearingBetween(last, rider);
    _lastForBearing = rider;
  }

  CameraPosition get _cameraPosition {
    final target = widget.riderPosition ?? widget.center;
    return widget.navigating
        ? CameraPosition(target: target, zoom: 17, tilt: 45, bearing: _bearing)
        : CameraPosition(target: target, zoom: 15);
  }

  void _moveCamera() {
    _controller?.animateCamera(CameraUpdate.newCameraPosition(_cameraPosition));
  }

  void _recenter() {
    setState(() => _following = true);
    _moveCamera();
  }

  @override
  Widget build(BuildContext context) {
    final rider = widget.riderPosition;
    final destination = widget.destination;
    final markers = <Marker>{
      if (rider != null)
        Marker(
          markerId: const MarkerId('rider'),
          position: rider,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        ),
      if (destination != null)
        Marker(markerId: const MarkerId('destination'), position: destination),
    };

    final route = widget.routePoints;
    final polylines = <Polyline>{
      if (route != null && route.length > 1)
        Polyline(
          polylineId: const PolylineId('route'),
          points: route,
          color: const Color(0xFF7A0C0C),
          width: 5,
        ),
    };

    return Stack(
      children: [
        Listener(
          // A finger on the map means the rider wants to look around.
          onPointerDown: (_) {
            if (_following) setState(() => _following = false);
          },
          child: GoogleMap(
            initialCameraPosition: _cameraPosition,
            onMapCreated: (c) {
              _controller = c;
              _moveCamera();
            },
            markers: markers,
            polylines: polylines,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            compassEnabled: false,
          ),
        ),
        if (!_following)
          Positioned(
            right: 16,
            // Sits above the bottom sheet's collapsed header.
            bottom: MediaQuery.sizeOf(context).height * 0.35,
            child: FloatingActionButton.extended(
              heroTag: 'recenter',
              backgroundColor: AppColors.surface,
              foregroundColor: AppColors.primary,
              onPressed: _recenter,
              icon: const Icon(Icons.navigation),
              label: const Text('Re-center'),
            ),
          ),
      ],
    );
  }
}

double _rad(double deg) => deg * math.pi / 180;

double _distanceMeters(LatLng a, LatLng b) {
  const r = 6371000.0;
  final dLat = _rad(b.latitude - a.latitude);
  final dLng = _rad(b.longitude - a.longitude);
  final h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(_rad(a.latitude)) *
          math.cos(_rad(b.latitude)) *
          math.pow(math.sin(dLng / 2), 2);
  return 2 * r * math.asin(math.sqrt(h));
}

double _bearingBetween(LatLng a, LatLng b) {
  final y =
      math.sin(_rad(b.longitude - a.longitude)) * math.cos(_rad(b.latitude));
  final x =
      math.cos(_rad(a.latitude)) * math.sin(_rad(b.latitude)) -
      math.sin(_rad(a.latitude)) *
          math.cos(_rad(b.latitude)) *
          math.cos(_rad(b.longitude - a.longitude));
  return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
}
