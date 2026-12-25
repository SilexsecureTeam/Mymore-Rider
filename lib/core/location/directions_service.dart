import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import '../config/app_config.dart';

typedef RouteQuery = ({
  double originLat,
  double originLng,
  double destLat,
  double destLng,
});

final _directionsDioProvider = Provider<Dio>((ref) {
  return Dio(
    BaseOptions(
      baseUrl: 'https://maps.googleapis.com/maps/api',
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
    ),
  );
});

/// A Google Directions driving route: the line to draw plus the road distance
/// and drive time Google reports for it.
class RouteResult {
  const RouteResult({
    required this.points,
    required this.distanceKm,
    required this.durationMinutes,
  });

  final List<LatLng> points;
  final double distanceKm;
  final int durationMinutes;
}

final routeProvider = FutureProvider.family<RouteResult?, RouteQuery>((
  ref,
  query,
) async {
  if (AppConfig.googleMapsApiKey.isEmpty) return null;
  try {
    final response = await ref
        .read(_directionsDioProvider)
        .get(
          '/directions/json',
          queryParameters: {
            'origin': '${query.originLat},${query.originLng}',
            'destination': '${query.destLat},${query.destLng}',
            'mode': 'driving',
            'key': AppConfig.googleMapsApiKey,
          },
        );
    final data = Map<String, dynamic>.from(response.data as Map);
    final routes = data['routes'] as List? ?? const [];
    if (routes.isEmpty) return null;
    final route = routes.first as Map;
    final leg = (route['legs'] as List).first as Map;
    final encoded = (route['overview_polyline'] as Map)['points'] as String;
    return RouteResult(
      points: decodePolyline(encoded),
      distanceKm: ((leg['distance'] as Map)['value'] as num).toDouble() / 1000,
      durationMinutes: (((leg['duration'] as Map)['value'] as num) / 60)
          .round(),
    );
  } catch (_) {
    return null;
  }
});

List<LatLng> decodePolyline(String encoded) {
  final points = <LatLng>[];
  var index = 0;
  var lat = 0;
  var lng = 0;

  while (index < encoded.length) {
    int result = 0;
    int shift = 0;
    int byte;
    do {
      byte = encoded.codeUnitAt(index++) - 63;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20);
    lat += (result & 1) != 0 ? ~(result >> 1) : (result >> 1);

    result = 0;
    shift = 0;
    do {
      byte = encoded.codeUnitAt(index++) - 63;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20);
    lng += (result & 1) != 0 ? ~(result >> 1) : (result >> 1);

    points.add(LatLng(lat / 1e5, lng / 1e5));
  }

  return points;
}
