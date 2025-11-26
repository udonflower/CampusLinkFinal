import 'package:google_maps_flutter/google_maps_flutter.dart';

class Poi {
  final String id;
  final String name;
  final List<String> aliases;
  final LatLng coord;
  const Poi({required this.id, required this.name, required this.coord, this.aliases = const []});
}

/// Minimal POI set for UTHM Parit Raja used by the demo tasks.
/// Coordinates are approximate; you can replace with authoritative values later.
const List<Poi> uthmPois = [
  Poi(
    id: 'tunku_tun_aminah_library',
    name: 'Tunku Tun Aminah Library',
    coord: LatLng(1.86185, 103.08540),
    aliases: ['Library', 'Perpustakaan Tunku Tun Aminah'],
  ),
  Poi(
    id: 'fkee',
    name: 'Faculty of Electrical and Electronic Engineering (FKEE)',
    coord: LatLng(1.86120, 103.08680),
    aliases: ['FKEE'],
  ),
  Poi(
    id: 'fsktm',
    name: 'Faculty of Computer Science and Information Technology (FSKTM)',
    coord: LatLng(1.86100, 103.08320),
    aliases: ['FSKTM'],
  ),
  Poi(
    id: 'fkmp',
    name: 'Faculty of Mechanical and Manufacturing Engineering (FKMP)',
    coord: LatLng(1.85890, 103.08620),
    aliases: ['FKMP'],
  ),
  Poi(
    id: 'fkaab',
    name: 'Faculty of Civil Engineering and Built Environment (FKAAB)',
    coord: LatLng(1.86440, 103.08250),
    aliases: ['FKAAB'],
  ),
  Poi(
    id: 'fptp',
    name: 'Faculty of Technology Management and Business (FPTP)',
    coord: LatLng(1.85990, 103.08290),
    aliases: ['FPTP'],
  ),
  Poi(
    id: 'fptv',
    name: 'Faculty of Technical and Vocational Education (FPTV)',
    coord: LatLng(1.86290, 103.08180),
    aliases: ['FPTV'],
  ),
  Poi(
    id: 'fast',
    name: 'Faculty of Applied Sciences and Technology (FAST)',
    coord: LatLng(1.86360, 103.08460),
    aliases: ['FAST'],
  ),
  Poi(
    id: 'health_centre',
    name: 'University Health Centre',
    coord: LatLng(1.86470, 103.08800),
    aliases: ['Pusat Kesihatan Universiti'],
  ),
  Poi(
    id: 'registrar',
    name: "Registrar's Office",
    coord: LatLng(1.86260, 103.08410),
    aliases: ['Registrar'],
  ),
  Poi(
    id: 'aux_police',
    name: 'Office of Auxiliary Police and Security Management',
    coord: LatLng(1.86080, 103.08740),
    aliases: ['Security Office', 'Auxiliary Police'],
  ),
  Poi(
    id: 'kk_tun_dr_ismail',
    name: 'Kolej Kediaman Tun Dr. Ismail',
    coord: LatLng(1.86630, 103.08750),
    aliases: ['KK Tun Dr. Ismail'],
  ),
];

LatLng? resolvePlaceToLatLng(String text) {
  return resolvePlaceToPoi(text)?.coord;
}

/// Returns the best-matching POI for a free-text place string, or null if none.
Poi? resolvePlaceToPoi(String text) {
  final t = text.toLowerCase().trim();
  // First pass: exact name match
  for (final p in uthmPois) {
    if (p.name.toLowerCase() == t) return p;
  }
  // Second: contains/acronym/alias
  for (final p in uthmPois) {
    if (p.name.toLowerCase().contains(t)) return p;
    for (final a in p.aliases) {
      if (a.toLowerCase() == t || t.contains(a.toLowerCase()) || a.toLowerCase().contains(t)) {
        return p;
      }
    }
  }
  // Third: token-based contains
  for (final p in uthmPois) {
    final tokens = p.name.toLowerCase().split(RegExp(r'\s+|[()]+|,')).where((e) => e.isNotEmpty);
    for (final tok in tokens) {
      if (t.contains(tok)) return p;
    }
  }
  return null;
}
