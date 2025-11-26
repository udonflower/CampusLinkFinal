import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:latlong2/latlong.dart' as lt;
import '../../theme/brand.dart';
import '../../util/geo.dart';

/// Platform-adaptive campus map:
/// - Web: OpenStreetMap via flutter_map (no API key required)
/// - Mobile (Android/iOS): Google Maps native widget
class CampusMap extends StatelessWidget {
  final LatLng from; // google_maps_flutter LatLng
  final LatLng to;   // google_maps_flutter LatLng
  final double height;
  final bool showDistanceChip;

  const CampusMap({
    super.key,
    required this.from,
    required this.to,
    this.height = 220,
    this.showDistanceChip = true,
  });

  lt.LatLng _toLt(LatLng g) => lt.LatLng(g.latitude, g.longitude);

  @override
  Widget build(BuildContext context) {
    // Compute mid camera position
    final midLat = (from.latitude + to.latitude) / 2.0;
    final midLng = (from.longitude + to.longitude) / 2.0;

    final km = haversineKm(from, to);
    final eta = walkingEtaFromKm(km);

    final points = <lt.LatLng>[_toLt(from), _toLt(to)];
    final mapBody = fm.FlutterMap(
      options: fm.MapOptions(
        initialCenter: lt.LatLng(midLat, midLng),
        initialZoom: 16,
        interactionOptions: const fm.InteractionOptions(
          flags: fm.InteractiveFlag.all & ~fm.InteractiveFlag.rotate,
        ),
      ),
      children: [
        fm.TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.example.testv1',
        ),
        fm.PolylineLayer(
          polylines: [
            fm.Polyline(points: points, color: const Color(0xFF1F4E79), strokeWidth: 4),
          ],
        ),
        fm.MarkerLayer(
          markers: [
            fm.Marker(
              point: _toLt(from),
              width: 40,
              height: 40,
              child: _pin(color: BrandColors.primary.resolveFrom(context)),
            ),
            fm.Marker(
              point: _toLt(to),
              width: 40,
              height: 40,
              child: _pin(color: BrandColors.accent.resolveFrom(context)),
            ),
          ],
        ),
      ],
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            mapBody,
            if (showDistanceChip)
              Positioned(
                left: 12,
                top: 12,
                child: _DistanceChip(km: km, eta: eta),
              ),
          ],
        ),
      ),
    );
  }

  // Simple pin widget for OSM markers
  Widget _pin({required Color color}) {
    return Container(
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Icon(CupertinoIcons.location_solid, color: color, size: 22),
      ),
    );
  }
}

// Simple pin widget for OSM markers
Widget _pin({required Color color}) {
  return Container(
    decoration: BoxDecoration(
      color: color.withOpacity(0.15),
      shape: BoxShape.circle,
    ),
    child: Center(
      child: Icon(CupertinoIcons.location_solid, color: color, size: 22),
    ),
  );
}

class _DistanceChip extends StatelessWidget {
  final double km; // straight-line
  final String eta; // approx walking ETA
  const _DistanceChip({required this.km, required this.eta});

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoColors.systemGrey6.resolveFrom(context).withOpacity(0.92);
    final fg = CupertinoColors.label.resolveFrom(context);
    final accent = BrandColors.accent.resolveFrom(context);

    String kmText;
    if (km < 1) {
      kmText = '${(km * 1000).round()} m';
    } else {
      kmText = '${km.toStringAsFixed(km < 10 ? 1 : 0)} km';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: CupertinoColors.black.withOpacity(0.08), blurRadius: 8, offset: const Offset(0, 4)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(CupertinoIcons.location, size: 16),
          const SizedBox(width: 6),
          Text(kmText, style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
          const SizedBox(width: 8),
          Container(width: 4, height: 4, decoration: const BoxDecoration(color: CupertinoColors.inactiveGray, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Icon(CupertinoIcons.time, size: 16, color: accent),
          const SizedBox(width: 6),
          Text(eta, style: TextStyle(color: fg)),
        ],
      ),
    );
  }
}
