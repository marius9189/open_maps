import 'package:open_maps_core/open_maps_core.dart';

/// Ein Punkt auf der Karte, den es nur wegen einer Bewertung gibt – auch wenn
/// OSM dort keinen POI (mehr) kennt. Deshalb bewusst getrennt von den
/// OSM-POIs und den eigenen Orten.
class MapReviewPoint {
  const MapReviewPoint({
    required this.name,
    required this.point,
    required this.count,
  });

  final String name;
  final GeoPoint point;

  /// Zahl der Bewertungen am Subjekt, ohne Änderungen doppelt zu zählen.
  final int count;
}

/// Fasst Bewertungen je Geo-Subjekt zusammen. Eine Änderung trägt dieselbe
/// Kennung wie die ursprüngliche Bewertung und zählt deshalb nicht mit.
/// Bewertungspunkte, deren Name zum Suchtext passt. [within] grenzt auf den
/// sichtbaren Ausschnitt ein; ohne Angabe zählt der ganze geladene Satz.
List<MapReviewPoint> matchingReviewPoints(
  Iterable<MapReviewPoint> points,
  String query, {
  GeoBounds? within,
  int limit = 5,
}) {
  final needle = normalizeSearchText(query);
  if (needle.isEmpty) return const [];
  return points
      .where((point) =>
          normalizeSearchText(point.name).contains(needle) &&
          (within == null || within.contains(point.point)))
      .take(limit)
      .toList(growable: false);
}

List<MapReviewPoint> reviewPointsOf(Iterable<Review> reviews) {
  final bySubject = <String, MapReviewPoint>{};
  final seen = <String, Set<String>>{};
  for (final review in reviews) {
    final geo = GeoUri.tryParse(review.subject);
    final name = geo?.query?.trim();
    if (geo == null || name == null || name.isEmpty) continue;

    final ids = seen.putIfAbsent(review.subject, () => <String>{});
    final added = ids.add(review.id) ? 1 : 0;
    final existing = bySubject[review.subject];
    bySubject[review.subject] = MapReviewPoint(
      name: name,
      point: GeoPoint(geo.lat, geo.lon),
      count: (existing?.count ?? 0) + added,
    );
  }
  return bySubject.values.toList(growable: false);
}
