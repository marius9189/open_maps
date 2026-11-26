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
    this.kind,
    this.placeId,
  });

  final String label;
  final String? subtitle;
  final GeoPoint point;
  final String categoryId;
  final String source;
  final String? sourceRef;
  final double? distanceMeters;

  /// Grobe Art des Treffers, z. B. `city`, `district`, `locality`, `house`.
  /// Bestimmt, wie weit ein aufgelöster Ortsname greift.
  final String? kind;

  /// Gesetzt, wenn der Treffer ein bereits gemerkter Ort ist. Dann führt der
  /// Weg direkt in dessen Details statt in einen neuen Entwurf.
  final String? placeId;
}

/// Ergebnis einer Suche. [scopeLabel] sagt, worauf die Suche eingegrenzt
/// wurde („Linden"), damit die Oberfläche das anzeigen kann.
class SearchOutcome {
  const SearchOutcome(this.results, {this.scopeLabel});

  final List<SearchResult> results;
  final String? scopeLabel;

  bool get isScoped => scopeLabel != null;
}

/// Suche. Jetzt Photon, später Meilisearch über dem kanonischen Bestand.
abstract interface class SearchProvider {
  Future<SearchOutcome> search(
    String query, {
    GeoPoint? near,
    int limit = 10,
    GeoBounds? within,
    List<String>? tags,
  });
}
