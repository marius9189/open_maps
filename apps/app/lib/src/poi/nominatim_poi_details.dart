import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:open_maps_core/open_maps_core.dart';

import '../config/services.dart';
import '../language.dart';

/// Holt Adresse, Öffnungszeiten, Website und Telefon aus OpenStreetMap.
///
/// Ein Aufruf reicht: mit bekannter OSM-ID per `lookup`, sonst per `reverse`
/// am Punkt. Ohne ID und ohne passenden Rückwärtstreffer wird einmal über
/// den Namen in der Umgebung gesucht. Nominatim erlaubt eine Anfrage pro
/// Sekunde – die hält der Adapter selbst ein.
class NominatimPoiDetailsSource implements PoiDetailsSource {
  NominatimPoiDetailsSource({
    http.Client? client,
    Services? services,
  })  : _client = client ?? http.Client(),
        services = services ?? Services();

  final Services services;
  final http.Client _client;
  final Map<String, Future<PoiDetails?>> _cache = {};
  DateTime _lastRequest = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  Future<PoiDetails?> forPoi({
    required GeoPoint point,
    String? name,
    String? sourceRef,
  }) {
    // Der Host gehört in den Schlüssel: nach einem Wechsel in den
    // Einstellungen darf der alte Server nicht aus dem Zwischenspeicher
    // antworten.
    final key = '${services.nominatimBase}|'
        '${sourceRef ?? '${point.lat.toStringAsFixed(5)},'
            '${point.lon.toStringAsFixed(5)}|${name ?? ''}'}';
    // Das laufende Future cachen: Blatt-Kopf und Info-Block fragen sonst
    // gleichzeitig und lösen zwei Nominatim-Aufrufe aus.
    return _cache[key] ??= _load(point: point, name: name, sourceRef: sourceRef);
  }

  Future<PoiDetails?> _load({
    required GeoPoint point,
    String? name,
    String? sourceRef,
  }) async {
    PoiDetails? details;
    final osmId = _parseOsmId(sourceRef);
    if (osmId != null) {
      details = await _lookup(osmId);
    }
    // Ein benannter POI ist über die Namenssuche genauer zu treffen als über
    // die Rückwärtsauflösung, die auch das Gebäude daneben liefern kann.
    if (details == null && name != null && name.trim().isNotEmpty) {
      details = await _search(name, point);
    }
    details ??= await _reverse(point);
    return details;
  }

  Future<PoiDetails?> _lookup(String osmId) async {
    final json = await _get('/lookup', {
      'osm_ids': osmId,
      'format': 'jsonv2',
      'extratags': '1',
      'addressdetails': '1',
    });
    return _first(json);
  }

  Future<PoiDetails?> _reverse(GeoPoint point) async {
    final json = await _get('/reverse', {
      'lat': point.lat.toStringAsFixed(6),
      'lon': point.lon.toStringAsFixed(6),
      'format': 'jsonv2',
      'zoom': '18',
      'extratags': '1',
      'addressdetails': '1',
    });
    if (json is! Map || json['error'] != null) return null;
    return _toDetails(json);
  }

  Future<PoiDetails?> _search(String name, GeoPoint point) async {
    final d = 0.004; // rund 400 m
    final json = await _get('/search', {
      'q': name,
      'format': 'jsonv2',
      'limit': '1',
      'bounded': '1',
      'viewbox': '${point.lon - d},${point.lat + d},'
          '${point.lon + d},${point.lat - d}',
      'extratags': '1',
      'addressdetails': '1',
    });
    return _first(json);
  }

  Future<Object?> _get(String path, Map<String, String> params) async {
    await _respectRateLimit();
    final uri = services.nominatim(path, params);
    try {
      final response = await _client.get(
        uri,
        headers: {'Accept': 'application/json', 'Accept-Language': Language.code},
      ).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return null;
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      return null;
    }
  }

  Future<void> _respectRateLimit() async {
    final since = DateTime.now().difference(_lastRequest);
    if (since < const Duration(milliseconds: 1100)) {
      await Future<void>.delayed(
        const Duration(milliseconds: 1100) - since,
      );
    }
    _lastRequest = DateTime.now();
  }

  PoiDetails? _first(Object? json) {
    if (json is! List || json.isEmpty) return null;
    final item = json.first;
    return item is Map ? _toDetails(item) : null;
  }

  PoiDetails? _toDetails(Map json) {
    final address = json['address'] is Map ? json['address'] as Map : const {};
    final extras = json['extratags'] is Map ? json['extratags'] as Map : const {};

    String? text(Object? value) {
      if (value is! String) return null;
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    final rawType = text(json['osm_type'])?.toLowerCase();
    final osmType = rawType == 'node' || rawType == 'way' || rawType == 'relation'
        ? rawType
        : null;
    final rawId = json['osm_id'];
    final osmId = rawId is num
        ? rawId.toInt()
        : int.tryParse(rawId?.toString() ?? '');

    double? coord(Object? value) {
      if (value is num) return value.toDouble();
      return double.tryParse(value?.toString() ?? '');
    }

    return PoiDetails(
      name: text(json['name']),
      lat: coord(json['lat']),
      lon: coord(json['lon']),
      description: text(extras['description']),
      street: text(address['road']) ?? text(address['pedestrian']),
      houseNumber: text(address['house_number']),
      postcode: text(address['postcode']),
      city: text(address['city']) ??
          text(address['town']) ??
          text(address['village']) ??
          text(address['municipality']),
      countryCode: text(address['country_code'])?.toUpperCase(),
      website: _url(text(extras['website']) ?? text(extras['contact:website'])),
      phone: text(extras['phone']) ?? text(extras['contact:phone']),
      openingHours: text(extras['opening_hours']),
      operator: text(extras['operator']),
      wheelchair: _wheelchair(text(extras['wheelchair'])),
      cuisine: text(extras['cuisine']),
      osmType: osmType,
      osmId: osmId,
      osmUrl: osmType != null && osmId != null
          ? services.osm.objectUri(osmType, osmId).toString()
          : null,
    );
  }

  /// `osm:node/123` → `N123`, wie Nominatim es erwartet.
  String? _parseOsmId(String? sourceRef) {
    if (sourceRef == null) return null;
    final match = RegExp(r'^osm:(node|way|relation)/(\d+)$').firstMatch(sourceRef);
    if (match == null) return null;
    final prefix = switch (match.group(1)) {
      'node' => 'N',
      'way' => 'W',
      _ => 'R',
    };
    return '$prefix${match.group(2)}';
  }

  String? _url(String? value) {
    if (value == null) return null;
    if (value.startsWith('http://') || value.startsWith('https://')) {
      return value;
    }
    return 'https://$value';
  }

  WheelchairAccess? _wheelchair(String? value) => switch (value) {
        'yes' => WheelchairAccess.yes,
        'limited' => WheelchairAccess.limited,
        'no' => WheelchairAccess.no,
        _ => null,
      };
}
