import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:open_maps_core/open_maps_core.dart';

/// Für diesen Punkt gibt es keine vorberechneten Daten – der Aufrufer sucht
/// dann über Overpass weiter.
class PoiArchiveMiss implements Exception {
  const PoiArchiveMiss();
}

/// Vorberechnete POI-Kacheln (siehe `tools/pois`): je Region, Kachel und
/// Kategorie eine kleine Liste aus Name und Punkt. Nur die Kacheln um den
/// Suchpunkt werden geladen und bleiben im Speicher.
class PoiArchive {
  PoiArchive({http.Client? client, Uri? base})
      : _client = client ?? http.Client(),
        _base = base ?? Uri.base.resolve('pois/');

  final http.Client _client;
  final Uri _base;

  /// Wie weit die Kategoriensuche reicht – wie bei Overpass (`around:6000`).
  static const radiusMeters = 6000.0;

  /// Mehr Kacheln für einen Suchlauf (z. B. sehr weiter Kartenausschnitt)
  /// kosten zu viele Anfragen; dann übernimmt der Rückfall.
  static const maxTilesPerSearch = 9;

  Future<List<_Region>>? _index;
  final Map<String, Future<List<_Poi>>> _files = {};

  Future<List<SearchResult>> search(
    String categoryId, {
    GeoPoint? near,
    GeoBounds? within,
    int limit = 30,
  }) async {
    final origin = near ?? within?.center;
    if (origin == null) throw const PoiArchiveMiss();
    final region = await _regionFor(origin);
    if (region == null) throw const PoiArchiveMiss();

    final bounds = within ?? boundsAround(origin, radiusMeters);
    final tiles = _tilesCovering(region, bounds);
    if (tiles.isEmpty) throw const PoiArchiveMiss();
    final batches = await Future.wait([
      for (final tile in tiles) _file(region, tile.$1, tile.$2, categoryId),
    ]);

    final hits = <(double, SearchResult)>[];
    for (final entries in batches) {
      for (final entry in entries) {
        final result = SearchResult(
          label: entry.name,
          point: GeoPoint(entry.lat, entry.lon),
          categoryId: categoryId,
          source: 'osm',
          distanceMeters: distanceMeters(origin, GeoPoint(entry.lat, entry.lon)),
        );
        if (!_inside(result, within)) continue;
        hits.add((result.distanceMeters!, result));
      }
    }
    hits.sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final hit in hits.take(limit)) hit.$2];
  }

  /// Kacheln, die [bounds] berühren; leer, wenn es mehr als
  /// [maxTilesPerSearch] wären.
  List<(int, int)> _tilesCovering(_Region region, GeoBounds bounds) {
    final size = region.tileSize;
    final maxIndex = (360 / size).ceil() - 1;
    final maxY = (180 / size).ceil() - 1;
    int clamp(int value, int max) =>
        value < 0 ? 0 : (value > max ? max : value);
    final xMin = clamp(((bounds.west + 180) / size).floor(), maxIndex);
    final xMax = clamp(((bounds.east + 180) / size).floor(), maxIndex);
    final yMin = clamp(((bounds.south + 90) / size).floor(), maxY);
    final yMax = clamp(((bounds.north + 90) / size).floor(), maxY);
    final count = (xMax - xMin + 1) * (yMax - yMin + 1);
    if (count <= 0 || count > maxTilesPerSearch) return const [];
    return [
      for (var x = xMin; x <= xMax; x++)
        for (var y = yMin; y <= yMax; y++) (x, y),
    ];
  }

  bool _inside(SearchResult result, GeoBounds? within) {
    if (within != null) {
      return result.point.lat >= within.south &&
          result.point.lat <= within.north &&
          result.point.lon >= within.west &&
          result.point.lon <= within.east;
    }
    return (result.distanceMeters ?? double.infinity) <= radiusMeters;
  }

  /// Kleinste passende Region zuerst – ein Stadt-Auszug gewinnt gegen das Land.
  Future<_Region?> _regionFor(GeoPoint point) async {
    final index = await (_index ??= _loadIndex());
    for (final region in index) {
      if (region.contains(point)) return region;
    }
    return null;
  }

  Future<List<_Region>> _loadIndex() async {
    final data = await _getJson(_base.resolve('index.json'));
    final regions = data['regions'];
    if (regions is! List) throw const PoiArchiveMiss();
    final parsed = <_Region>[];
    for (final item in regions) {
      if (item is! Map) continue;
      final bbox = item['bbox'];
      final path = item['path'];
      final id = item['id'];
      if (bbox is! List || bbox.length != 4 || path is! String || id is! String) {
        continue;
      }
      final west = (bbox[0] as num).toDouble();
      final south = (bbox[1] as num).toDouble();
      final east = (bbox[2] as num).toDouble();
      final north = (bbox[3] as num).toDouble();
      final tileSize = item['tileSize'];
      // Ältere Regionsdateien ohne Kacheln kennen wir nicht mehr; der
      // Rückfall über Photon übernimmt.
      if (tileSize is! num || tileSize <= 0) continue;
      parsed.add(_Region(
        id,
        path.endsWith('/') ? path : '$path/',
        west,
        south,
        east,
        north,
        tileSize.toDouble(),
      ));
    }
    return parsed;
  }

  Future<List<_Poi>> _file(_Region region, int x, int y, String categoryId) {
    final key = '${region.id}/$x/$y/$categoryId';
    return _files[key] ??= _readFile(region, x, y, categoryId);
  }

  Future<List<_Poi>> _readFile(
    _Region region,
    int x,
    int y,
    String categoryId,
  ) async {
    final url = _base.resolve(
      '${region.path}tiles/$x/$y/$categoryId.json',
    );
    final response = await _client.get(url).timeout(const Duration(seconds: 10));
    // Eine Kategorie ohne Treffer wird nicht geschrieben.
    if (response.statusCode == 404) return const [];
    if (response.statusCode != 200) throw const PoiArchiveMiss();
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (data is! List) throw const PoiArchiveMiss();
    return [
      for (final item in data)
        if (item is List && item.length >= 3)
          _Poi(
            item[0] as String,
            (item[1] as num).toDouble(),
            (item[2] as num).toDouble(),
          ),
    ];
  }

  Future<Map<String, dynamic>> _getJson(Uri url) async {
    final response = await _client.get(url).timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) throw const PoiArchiveMiss();
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (data is! Map<String, dynamic>) throw const PoiArchiveMiss();
    return data;
  }

  void dispose() => _client.close();
}

/// Kategoriensuche: vorberechnete Kacheln, wo es sie gibt, sonst der Rückfall.
class PoiFileCategorySearch implements CategorySearchProvider {
  PoiFileCategorySearch({PoiArchive? archive, CategorySearchProvider? fallback})
      : _archive = archive ?? PoiArchive(),
        _fallback = fallback;

  final PoiArchive _archive;
  final CategorySearchProvider? _fallback;

  @override
  Future<List<SearchResult>> searchCategory(
    String categoryId, {
    GeoPoint? near,
    int limit = 30,
    GeoBounds? within,
  }) async {
    try {
      return await _archive.search(
        categoryId,
        near: near,
        within: within,
        limit: limit,
      );
    } catch (_) {
      // Auch Netzfehler und abgebrochene Anfragen gehen an den Rückfall,
      // statt die Suche auf den Namensweg von Photon fallen zu lassen.
      if (_fallback == null) return const [];
      return _fallback.searchCategory(
        categoryId,
        near: near,
        limit: limit,
        within: within,
      );
    }
  }
}

class _Region {
  const _Region(
    this.id,
    this.path,
    this.west,
    this.south,
    this.east,
    this.north,
    this.tileSize,
  );

  final String id;
  final String path;
  final double west;
  final double south;
  final double east;
  final double north;
  final double tileSize;

  bool contains(GeoPoint point) =>
      point.lat >= south &&
      point.lat <= north &&
      point.lon >= west &&
      point.lon <= east;
}

class _Poi {
  const _Poi(this.name, this.lat, this.lon);

  final String name;
  final double lat;
  final double lon;
}
