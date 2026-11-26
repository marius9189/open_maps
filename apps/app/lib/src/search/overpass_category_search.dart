import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:open_maps_core/open_maps_core.dart';

/// Kategoriensuche über Overpass: alle benannten POIs einer Kategorie im
/// Umkreis oder im sichtbaren Kartenausschnitt. Photon kann nur nach Namen
/// suchen, deshalb dieser zweite Weg für Kategorien.
class OverpassCategorySearch implements CategorySearchProvider {
  OverpassCategorySearch({
    http.Client? client,
    List<String>? endpoints,
  })  : _client = client ?? http.Client(),
        _endpoints = endpoints ?? _defaultEndpoints;

  static const _defaultEndpoints = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
  ];

  final http.Client _client;
  final List<String> _endpoints;
  DateTime? _downUntil;

  @override
  Future<List<SearchResult>> searchCategory(
    String categoryId, {
    GeoPoint? near,
    int limit = 30,
    GeoBounds? within,
  }) async {
    final tags = osmTagsForCategory(categoryId);
    if (tags.isEmpty) return const [];

    final blockedUntil = _downUntil;
    if (blockedUntil != null && DateTime.now().isBefore(blockedUntil)) {
      throw Exception('Kategoriensuche gerade nicht erreichbar.');
    }

    final origin =
        near ?? within?.center ?? const GeoPoint(52.3759, 9.7320);
    final area = within == null
        ? 'around:6000,${origin.lat},${origin.lon}'
        : '${within.south},${within.west},${within.north},${within.east}';
    final clauses = tags.map((tag) {
      final split = tag.indexOf('=');
      final key = tag.substring(0, split);
      final value = tag.substring(split + 1);
      return 'nwr[$key=$value]($area);';
    }).join('\n');
    final query = '[out:json][timeout:15];\n(\n$clauses\n);\nout center $limit;';

    for (final endpoint in _endpoints) {
      try {
        final uri = Uri.parse(endpoint).replace(queryParameters: {'data': query});
        final response = await _client
            .get(uri, headers: {'Accept': 'application/json'})
            .timeout(const Duration(seconds: 8));
        if (response.statusCode != 200) continue;

        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (data is! Map) continue;
        final elements = data['elements'];
        if (elements is! List) continue;

        final results = <SearchResult>[];
        for (final element in elements) {
          final result = _toResult(element, categoryId, origin);
          if (result != null) results.add(result);
        }
        results.sort(
          (a, b) => (a.distanceMeters ?? double.infinity)
              .compareTo(b.distanceMeters ?? double.infinity),
        );
        _downUntil = null;
        return _dedupe(results).take(limit).toList(growable: false);
      } catch (_) {
        // Nächsten Endpunkt versuchen.
      }
    }

    _downUntil = DateTime.now().add(const Duration(minutes: 5));
    throw Exception('Kategoriensuche gerade nicht erreichbar.');
  }

  SearchResult? _toResult(dynamic element, String categoryId, GeoPoint? origin) {
    if (element is! Map) return null;
    final tags = element['tags'];
    if (tags is! Map) return null;

    final german = (tags['name:de'] as String?)?.trim();
    final plain = (tags['name'] as String?)?.trim();
    final name = (german != null && german.isNotEmpty) ? german : plain;
    if (name == null || name.isEmpty) return null;

    final elementType = element['type'];
    final center = element['center'];
    final lat = element['lat'] ?? (center is Map ? center['lat'] : null);
    final lon = element['lon'] ?? (center is Map ? center['lon'] : null);
    if (lat is! num || lon is! num) return null;
    final point = GeoPoint(lat.toDouble(), lon.toDouble());

    final street = [
      tags['addr:street'],
      tags['addr:housenumber'],
    ].whereType<String>().where((part) => part.isNotEmpty).join(' ');
    final location = [
      tags['addr:postcode'],
      tags['addr:city'],
    ].whereType<String>().where((part) => part.isNotEmpty).join(' ');
    final subtitle = [
      street,
      location,
    ].where((part) => part.isNotEmpty).join(' · ');

    final id = element['id'];
    return SearchResult(
      label: name,
      subtitle: subtitle.isEmpty ? null : subtitle,
      point: point,
      categoryId: categoryId,
      source: 'osm',
      sourceRef: elementType is String && id != null
          ? 'osm:$elementType/$id'
          : null,
      distanceMeters: origin == null ? null : distanceMeters(origin, point),
    );
  }

  List<SearchResult> _dedupe(List<SearchResult> sorted) {
    final kept = <SearchResult>[];
    for (final result in sorted) {
      final name = normalizeSearchText(result.label);
      final duplicate = kept.any(
        (other) =>
            normalizeSearchText(other.label) == name &&
            (result.distanceMeters == null ||
                other.distanceMeters == null ||
                (result.distanceMeters! - other.distanceMeters!).abs() < 150),
      );
      if (!duplicate) kept.add(result);
    }
    return kept;
  }
}
