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
    this.nameMatch = true,
  });

  final String title;

  /// Einleitungstext, reiner Text (kein Wikitext).
  final String extract;
  final String url;
  final String? thumbnailUrl;
  final GeoPoint? point;
  final double? distanceMeters;

  /// Trägt der Titel den Ortsnamen (oder ein aussagekräftiges Wort davon)?
  /// Falsch heißt: nur ein Artikel in der Nähe, kein Treffer zum Ort.
  final bool nameMatch;
}
