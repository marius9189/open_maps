import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:open_maps_core/open_maps_core.dart';

import '../config/services.dart';
import '../language.dart';
import 'photon_search.dart';

/// Kategoriensuche über Photons Kategoriefilter (`include=osm.key.value`).
/// Braucht keinen Suchtext und funktioniert weltweit; Photon liefert die
/// nächsten benannten POIs im Umkreis, höchstens 50 je Anfrage.
class PhotonCategorySearch implements CategorySearchProvider {
  PhotonCategorySearch({http.Client? client, Services? services})
      : _client = client ?? http.Client(),
        services = services ?? Services();

  final http.Client _client;
  final Services services;

  static const _timeout = Duration(seconds: 10);
  static const _maxLimit = 50;
  static const _radiusKm = 6.0;

  @override
  Future<List<SearchResult>> searchCategory(
    String categoryId, {
    GeoPoint? near,
    int limit = 30,
    GeoBounds? within,
  }) async {
    final include = _includeFor(categoryId);
    if (include.isEmpty || limit <= 0) return const [];
    final origin = near ?? within?.center;
    if (origin == null) return const [];

    final maxResults = limit > _maxLimit ? _maxLimit : limit;
    final radius = within == null ? _radiusKm : _boxRadiusKm(origin, within);
    final uri = Uri.parse('${services.photonBase}/reverse').replace(
      queryParameters: {
        'lon': origin.lon.toStringAsFixed(5),
        'lat': origin.lat.toStringAsFixed(5),
        'radius': radius.toStringAsFixed(1),
        'include': include,
        'limit': '$maxResults',
        'lang': Language.code,
      },
    );

    final response = await _client
        .get(uri, headers: {'Accept': 'application/json'})
        .timeout(_timeout);
    if (response.statusCode != 200) {
      throw SearchException('Photon antwortet mit ${response.statusCode}');
    }
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (data is! Map) return const [];
    final features = data['features'];
    if (features is! List) return const [];

    final results = <SearchResult>[];
    for (final feature in features) {
      final result = photonFeatureResult(
        feature,
        origin,
        categoryId: categoryId,
        requireName: true,
      );
      if (result == null) continue;
      if (within != null && !within.contains(result.point)) continue;
      results.add(result);
    }
    results.sort(
      (a, b) => (a.distanceMeters ?? double.infinity)
          .compareTo(b.distanceMeters ?? double.infinity),
    );
    return dedupeSearchResults(results)
        .take(maxResults)
        .toList(growable: false);
  }

  /// `amenity=pharmacy` wird zu `osm.amenity.pharmacy`; mehrere Tags einer
  /// Kategorie stehen kommagetrennt als ODER in einem `include`.
  String _includeFor(String categoryId) {
    final parts = <String>[];
    for (final tag in osmTagsForCategory(categoryId)) {
      final split = tag.indexOf('=');
      if (split <= 0 || split == tag.length - 1) continue;
      parts.add('osm.${tag.substring(0, split)}.${tag.substring(split + 1)}');
    }
    return parts.join(',');
  }

  /// Radius in km, der die ganze Box um [origin] abdeckt. Photon erlaubt
  /// höchstens 5000 km; die Box filtert ohnehin danach.
  double _boxRadiusKm(GeoPoint origin, GeoBounds within) {
    var maxMeters = 0.0;
    for (final corner in [
      GeoPoint(within.south, within.west),
      GeoPoint(within.south, within.east),
      GeoPoint(within.north, within.west),
      GeoPoint(within.north, within.east),
    ]) {
      final distance = distanceMeters(origin, corner);
      if (distance > maxMeters) maxMeters = distance;
    }
    return (maxMeters / 1000).clamp(0.1, 5000.0).toDouble();
  }
}
