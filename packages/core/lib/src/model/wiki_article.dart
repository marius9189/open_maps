import '../geo.dart';

/// Ein Wikipedia-Artikel in der Nähe eines Ortes.
class WikiArticle {
  const WikiArticle({
    required this.title,
    required this.extract,
    required this.url,
    this.thumbnailUrl,
    this.point,
    this.distanceMeters,
    this.wikidataId,
  });

  final String title;

  /// Einleitungstext, reiner Text (kein Wikitext).
  final String extract;
  final String url;
  final String? thumbnailUrl;
  final GeoPoint? point;
  final double? distanceMeters;

  /// Gemeinsames Subjekt in Wikidata. Damit lässt sich derselbe Artikel in
  /// mehreren Sprachen erkennen und nur einmal anzeigen.
  final String? wikidataId;
}
