import '../geo.dart';
import '../model/wiki_article.dart';

/// Wikipedia-Artikel rund um einen Punkt. Die Kartenkacheln kennen keine
/// Lexikoninhalte; sie kommen aus der Geosuche der Wikipedia-API.
abstract interface class WikiSource {
  Future<List<WikiArticle>> near(
    GeoPoint point, {
    String? name,
    double radiusMeters = 600,
    int limit = 3,
    bool nameSearch = true,
    String? countryCode,
  });
}
