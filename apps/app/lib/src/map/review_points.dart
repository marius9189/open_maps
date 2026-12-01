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

/// Suchtreffer aus eigenen Orten, Bewertungspunkten und Netztreffern.
///
/// Ein eigener Ort gewinnt gegen alles. Ein Bewertungspunkt gewinnt nur, wenn
/// weder ein eigener Ort noch ein Netz-POI denselben Namen an derselben Stelle
/// führt – sonst wäre er eine Dublette. Ein Netz-POI weicht nur dem eigenen
/// Ort.
List<SearchResult> mergeLocalSearchResults({
  required List<SearchResult> own,
  required List<SearchResult> review,
  required List<SearchResult> remote,
}) {
  bool samePlace(SearchResult a, SearchResult b) =>
      normalizeSearchText(a.label) == normalizeSearchText(b.label) &&
      distanceMeters(a.point, b.point) < 50;

  final reviewKept = review
      .where((result) =>
          !own.any((place) => samePlace(place, result)) &&
          !remote.any((place) => samePlace(place, result)))
      .toList();
  final remoteKept = remote
      .where((result) => !own.any((place) => samePlace(place, result)))
      .toList();
  return [...own, ...reviewKept, ...remoteKept];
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
  final queryWords = needle.split(' ');
  bool matches(String name) {
    final normalized = normalizeSearchText(name);
    if (normalized.isEmpty) return false;
    if (normalized.contains(needle)) return true;
    final nameWords = normalized.split(' ');
    // „Wilma Wunder Hannover“ trifft „Wilma Wunder“: der Ortszusatz steht
    // nicht im Bewertungsnamen. Umgekehrt reicht auch ein einzelnes Wort.
    final nameInQuery = nameWords.every(queryWords.contains);
    final queryInName = queryWords.every(nameWords.contains);
    return nameInQuery || queryInName;
  }

  return points
      .where((point) =>
          matches(point.name) &&
          (within == null || within.contains(point.point)))
      .take(limit)
      .toList(growable: false);
}

List<MapReviewPoint> reviewPointsOf(Iterable<Review> reviews) {
  // Nicht über den exakten Subjekt-String zusammenfassen: derselbe Ort kann
  // mit anderem Radius (`u=10`, `u=30`, `u=50`) oder anderer Schreibweise
  // mehrfach auftauchen. Name plus Nähe entscheidet, nicht der String.
  final groups = <_ReviewGroup>[];
  for (final review in reviews) {
    final geo = GeoUri.tryParse(review.subject);
    final name = geo?.query?.trim();
    if (geo == null || name == null || name.isEmpty) continue;
    final point = GeoPoint(geo.lat, geo.lon);
    final normalized = normalizeSearchText(name);

    _ReviewGroup? group;
    for (final candidate in groups) {
      if (candidate.normalized == normalized &&
          distanceMeters(candidate.point, point) < 50) {
        group = candidate;
        break;
      }
    }
    if (group == null) {
      group = _ReviewGroup(name: name, normalized: normalized, point: point);
      groups.add(group);
    }
    // Änderungen tragen dieselbe Kennung und zählen nicht doppelt.
    group.ids.add(review.id);
  }
  return [
    for (final group in groups)
      MapReviewPoint(
        name: group.name,
        point: group.point,
        count: group.ids.length,
      ),
  ];
}

class _ReviewGroup {
  _ReviewGroup({
    required this.name,
    required this.normalized,
    required this.point,
  });

  final String name;
  final String normalized;
  final GeoPoint point;
  final Set<String> ids = {};
}
