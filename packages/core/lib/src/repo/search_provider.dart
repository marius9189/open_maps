import '../geo.dart';

/// Ein Suchtreffer – Adresse oder POI. Die ID fehlt bei Fremdtreffern; sie
/// werden erst beim Merken zu einem [Place] mit eigener ULID.
class SearchResult {
  const SearchResult({
    required this.label,
    required this.point,
    this.subtitle,
    this.categoryId = 'other',
    this.source = 'photon',
    this.sourceRef,
    this.distanceMeters,
  });

  final String label;
  final String? subtitle;
  final GeoPoint point;
  final String categoryId;
  final String source;
  final String? sourceRef;
  final double? distanceMeters;
}

/// Suche. Jetzt Photon, später Meilisearch über dem kanonischen Bestand.
abstract interface class SearchProvider {
  Future<List<SearchResult>> search(
    String query, {
    GeoPoint? near,
    int limit = 10,
  });
}
