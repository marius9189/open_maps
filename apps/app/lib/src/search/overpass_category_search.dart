import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:open_maps_core/open_maps_core.dart';

import '../config/services.dart';

/// Kategoriensuche über Overpass: alle benannten POIs einer Kategorie im
/// Umkreis oder im sichtbaren Kartenausschnitt. Photon kann nur nach Namen
/// suchen, deshalb dieser zweite Weg für Kategorien.
class OverpassCategorySearch implements CategorySearchProvider {
  OverpassCategorySearch({
    http.Client? client,
    Services? services,
    this.fallback,
  })  : _client = client ?? http.Client(),
        _services = services ?? Services();

  /// Die Endpunkte kommen bei jeder Suche aus den Einstellungen; der Rückfall
  /// wechselt also ohne Neustart.
  final Services _services;

  /// Übernimmt, wenn kein Endpunkt eingetragen ist oder alle ausfallen.
  final CategorySearchProvider? fallback;

  List<String> get _endpoints => _services.overpassEndpoints;

  // Kein Standard-Endpunkt: den öffentlichen Spiegeln wird nicht vertraut.
  // Wer die Suche nutzen will, übergibt einen geprüften Endpunkt.

  /// Ein ausgefallener Endpunkt wird eine Minute nicht mehr gefragt. Vorher
  /// galt eine einzige Störung fünf Minuten lang für alle Endpunkte – jede
  /// Suche scheiterte dann sofort, ohne es erneut zu versuchen.
  static const _cooldown = Duration(seconds: 60);

  /// Serverseitig sind 15 s erlaubt; nach 8 s abzubrechen erklärte einen
  /// langsamen, aber gesunden Endpunkt für tot.
  static const _timeout = Duration(seconds: 20);

  final http.Client _client;
  final Map<String, DateTime> _coolingDown = {};

  /// Der Endpunkt, der zuletzt geantwortet hat, kommt zuerst dran. Sonst
  /// kostet jeder Suchlauf erst die Zeitlimits der toten Spiegel, bevor der
  /// einzige erreichbare drankommt.
  String? _preferred;

  @override
  Future<List<SearchResult>> searchCategory(
    String categoryId, {
    GeoPoint? near,
    int limit = 30,
    GeoBounds? within,
  }) async {
    final tags = osmTagsForCategory(categoryId);
    if (tags.isEmpty) return const [];
    if (_endpoints.isEmpty) {
      final next = fallback;
      if (next != null) {
        return next.searchCategory(
          categoryId,
          near: near,
          limit: limit,
          within: within,
        );
      }
      throw StateError('Kein Overpass-Endpunkt eingestellt.');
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

    final now = DateTime.now();
    final preferred = _preferred;
    final endpoints = [
      ?preferred,
      for (final endpoint in _endpoints)
        if (endpoint != preferred) endpoint,
    ];
    for (final endpoint in endpoints) {
      final blockedUntil = _coolingDown[endpoint];
      if (blockedUntil != null && now.isBefore(blockedUntil)) continue;
      try {
        final uri = Uri.parse(endpoint).replace(queryParameters: {'data': query});
        final response = await _client
            .get(uri, headers: {'Accept': 'application/json'})
            .timeout(_timeout);
        if (response.statusCode != 200) {
          _coolingDown[endpoint] = now.add(_cooldown);
          continue;
        }

        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (data is! Map) {
          _coolingDown[endpoint] = now.add(_cooldown);
          continue;
        }
        final elements = data['elements'];
        if (elements is! List) {
          _coolingDown[endpoint] = now.add(_cooldown);
          continue;
        }

        final results = <SearchResult>[];
        for (final element in elements) {
          final result = _toResult(element, categoryId, origin);
          if (result != null) results.add(result);
        }
        results.sort(
          (a, b) => (a.distanceMeters ?? double.infinity)
              .compareTo(b.distanceMeters ?? double.infinity),
        );
        _coolingDown.remove(endpoint);
        _preferred = endpoint;
        return dedupeSearchResults(results).take(limit).toList(growable: false);
      } catch (_) {
        // Nächsten Endpunkt versuchen.
        _coolingDown[endpoint] = now.add(_cooldown);
      }
    }

    final next = fallback;
    if (next != null) {
      return next.searchCategory(
        categoryId,
        near: near,
        limit: limit,
        within: within,
      );
    }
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
}
