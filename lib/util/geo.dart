import 'dart:math' as math;
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Computes great-circle distance using the Haversine formula.
/// Returns distance in kilometers.
double haversineKm(LatLng a, LatLng b) {
  const R = 6371.0; // km
  final dLat = _deg2rad(b.latitude - a.latitude);
  final dLon = _deg2rad(b.longitude - a.longitude);
  final lat1 = _deg2rad(a.latitude);
  final lat2 = _deg2rad(b.latitude);
  final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(lat1) * math.cos(lat2) * math.sin(dLon / 2) * math.sin(dLon / 2);
  final c = 2 * math.atan2(math.sqrt(h), math.sqrt(1 - h));
  return R * c;
}

double _deg2rad(double d) => d * math.pi / 180.0;

/// Approximates walking ETA string for a given distance in km.
String walkingEtaFromKm(double km) {
  // ~4.3 km/h average
  const metersPerSec = 1.2;
  final seconds = (km * 1000) / metersPerSec;
  final minutes = (seconds / 60).round();
  if (minutes < 1) return '<1 min';
  if (minutes < 60) return '$minutes min';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}
