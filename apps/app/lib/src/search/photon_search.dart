import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:open_maps_core/open_maps_core.dart';

/// Photon: öffentliche Adress- und POI-Suche, kein Key.
/// Später ersetzt ein Meilisearch-Adapter dieselbe Schnittstelle.
class PhotonSearch implements SearchProvider {
  PhotonSearch({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  @override
  Future<List<SearchResult>> search(
    String query, {
    GeoPoint? near,
    int limit = 10,
  }) async {
    final q = query.trim();
    if (q.length < 2) return const [];

    final params = <String, String>{
      'q': q,
      'limit': '$limit',
      'lang': 'de',
    };
    if (near != null) {
      params['lat'] = near.lat.toStringAsFixed(5);
      params['lon'] = near.lon.toStringAsFixed(5);
    }
    final uri = Uri.https('photon.komoot.io', '/api/', params);

    final response = await _client
        .get(uri, headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw SearchException('Photon antwortet mit ${response.statusCode}');
    }
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (data is! Map) return const [];
    final features = data['features'];
    if (features is! List) return const [];

    return features
        .map((f) => _toResult(f, near))
        .whereType<SearchResult>()
        .toList()
      // Photon gewichtet Nähe nur weich; die Liste soll trotzdem nach Distanz
      // sortiert sein.
      ..sort((a, b) => (a.distanceMeters ?? double.infinity)
          .compareTo(b.distanceMeters ?? double.infinity));
  }

  SearchResult? _toResult(dynamic feature, GeoPoint? near) {
    if (feature is! Map) return null;
    final props = feature['properties'];
    final geometry = feature['geometry'];
    if (props is! Map || geometry is! Map) return null;
    final coords = geometry['coordinates'];
    if (coords is! List || coords.length < 2) return null;
    final lon = (coords[0] as num).toDouble();
    final lat = (coords[1] as num).toDouble();

    final name = (props['name'] as String?)?.trim();
    final street = _joinStreet(props['street'], props['housenumber']);
    final location = [
      props['postcode'],
      props['city'],
    ].whereType<String>().join(' ');

    final label = (name == null || name.isEmpty) ? (street ?? location) : name;
    if (label.isEmpty) return null;

    final subtitleParts = [
      if (name != null && name.isNotEmpty) street,
      location,
    ].whereType<String>().where((s) => s.isNotEmpty);

    final osmType = _osmType(props['osm_type']);
    final osmId = props['osm_id'];
    final point = GeoPoint(lat, lon);

    return SearchResult(
      label: label,
      subtitle: subtitleParts.isEmpty ? null : subtitleParts.join(' · '),
      point: point,
      categoryId:
          categoryFromOsm(props['osm_key'] as String?, props['osm_value'] as String?),
      source: 'photon',
      sourceRef: osmType != null && osmId != null ? 'osm:$osmType/$osmId' : null,
      distanceMeters: near == null ? null : distanceMeters(near, point),
    );
  }

  String? _joinStreet(Object? street, Object? number) {
    final s = street as String?;
    if (s == null || s.isEmpty) return null;
    final n = number as String?;
    return (n == null || n.isEmpty) ? s : '$s $n';
  }

  /// Photon liefert `N`/`W`/`R`; wir schreiben die ausgeschriebene Form.
  String? _osmType(Object? value) {
    return switch (value) {
      'N' || 'node' => 'node',
      'W' || 'way' => 'way',
      'R' || 'relation' => 'relation',
      _ => null,
    };
  }
}

class SearchException implements Exception {
  SearchException(this.message);

  final String message;

  @override
  String toString() => message;
}
