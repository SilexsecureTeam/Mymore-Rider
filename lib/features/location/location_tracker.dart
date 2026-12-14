import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../../data/providers.dart';

/// The rider's own last-known GPS fix, updated on every stream tick
/// (independent of the throttled `POST /location` push) so the map can show
/// a live "you are here" marker instead of a static point.
final riderLivePositionProvider = StateProvider<LatLng?>((ref) => null);

/// GPS tracking, pushed to `POST /location` while the rider is online or
/// mid-delivery. On Android it runs as a foreground service (persistent
/// "You're online" notification), which also keeps the process alive so the
/// new-order poll and its local "New booking" alert keep working while the
/// app is in the background — the backend sends no rider pushes.
class LocationTracker {
  LocationTracker(this._ref);

  final Ref _ref;
  StreamSubscription<Position>? _sub;
  Timer? _timer;
  Position? _latest;
  bool _pushing = false;

  Future<void> start() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return;
    }

    await stop();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _push());
    _sub = Geolocator.getPositionStream(
      locationSettings: Platform.isAndroid
          ? AndroidSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 0,
              foregroundNotificationConfig: const ForegroundNotificationConfig(
                notificationTitle: "You're online",
                notificationText:
                    'Mymore Express Rider is looking for deliveries near you.',
                enableWakeLock: true,
                setOngoing: true,
              ),
            )
          : const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 0,
            ),
    ).listen(_onPosition);
  }

  void _onPosition(Position p) {
    _ref.read(riderLivePositionProvider.notifier).state = LatLng(
      p.latitude,
      p.longitude,
    );

    _latest = p;
  }

  Future<void> _push() async {
    final p = _latest;
    if (!Platform.isAndroid &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.paused) {
      return;
    }
    if (p == null ||
        _pushing ||
        DateTime.now().difference(p.timestamp) > const Duration(seconds: 15)) {
      return;
    }
    _pushing = true;
    try {
      await _ref
          .read(orderRepositoryProvider)
          .pushLocation(
            lat: p.latitude,
            lng: p.longitude,
            heading: p.heading,
            speed: p.speed,
          );
    } catch (_) {
      // Retry the latest fresh GPS fix on the next tick.
    } finally {
      _pushing = false;
    }
  }

  Future<void> stop() async {
    _timer?.cancel();
    _latest = null;
    await _sub?.cancel();
    _sub = null;
  }
}

final locationTrackerProvider = Provider<LocationTracker>(
  (ref) => LocationTracker(ref),
);
