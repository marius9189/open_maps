import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:open_maps_core/open_maps_core.dart';

/// Photon: öffentliche Adress- und POI-Suche, kein Key.
///
/// Enthält der Suchtext einen Ortsnamen („Apotheke Linden"), wird der Ort
/// zuerst aufgelöst und der Rest in seinem Umkreis gesucht. Das ist der
/// Unterschied zwischen „finde irgendwo" und „finde hier".
/// Später ersetzt ein Meilisearch-Adapter dieselbe Schnittstelle.
class PhotonSearch implements SearchProvider {
  PhotonSearch({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  /// Ebenen, die als Ortsname zählen.
  static const _placeLayers = ['city', 'district', 'locality', 'county'];

  @override
  Future<SearchOutcome> search(
    String query, {
    GeoPoint? near,
    int limit = 10,
    GeoBounds? within,
  }) async {
    final text = query.trim();
    if (text.length < 2) return const SearchOutcome([]);

    // Ausdrücklich auf den Kartenausschnitt begrenzt: keine Ortsnamen-
    // auflösung, die Box ist die Einschränkung.
    if (within != null) {
      final results = await _request(
        query: text,
        near: near,
        limit: limit,
        bbox: within,
      );
      return SearchOutcome(results, scopeLabel: 'Kartenausschnitt');
    }

    final scope = await _resolveScope(text, near);
    if (scope != null) {
      final scoped = await _request(
        query: scope.rest,
        near: scope.point,
        limit: limit,
        bbox: boundsAround(scope.point, scope.radiusMeters),
      );
      if (scoped.isNotEmpty) {
        return SearchOutcome(scoped, scopeLabel: scope.label);
      }
      // Im Umkreis nichts gefunden: lieber weitersuchen als leer bleiben.
    }

    return SearchOutcome(await _request(query: text, near: near, limit: limit));
  }

  /// Sucht im Text nach einem Ortsnamen – erst mehrwortig, dann einwortig,
  /// jeweils am Ende („Apotheke Linden") und am Anfang („Linden Apotheke").
  Future<_Scope?> _resolveScope(String text, GeoPoint? near) async {
    for (final candidate in _candidates(text)) {
      final hits = await _request(
        query: candidate.text,
        near: near,
        limit: 5,
        placeOnly: true,
      );
      if (hits.isEmpty) continue;

      // Ein einzelnes Wort ist schnell falsch geraten („Steintor" gibt es
      // mehrfach); mehrwortige Namen dürfen weiter weg liegen. Die Treffer
      // sind nach Namensgüte sortiert, hier zählt aber die Nähe: den ersten
      // nehmen, der im erlaubten Umkreis liegt.
      final limit = candidate.words > 1 ? 50000.0 : 25000.0;
      for (final hit in hits) {
        final distance = hit.distanceMeters;
        if (near != null && distance != null && distance > limit) continue;
        return _Scope(
          rest: candidate.rest,
          point: hit.point,
          label: hit.label,
          radiusMeters: _radiusFor(hit.kind),
        );
      }
    }
    return null;
  }

  List<_Candidate> _candidates(String text) {
    final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.length < 2) return const [];
    final out = <_Candidate>[];

    // Suffixe, längste zuerst: „Bäckerei am Steintor" → „am Steintor".
    for (var n = 3; n >= 1; n--) {
      if (words.length <= n) continue;
      out.add(_Candidate(
        words.sublist(words.length - n).join(' '),
        words.sublist(0, words.length - n).join(' '),
        n,
      ));
    }
    // Präfixe: „Linden Apotheke" → „Linden".
    for (var n = 3; n >= 1; n--) {
      if (words.length <= n) continue;
      out.add(_Candidate(
        words.sublist(0, n).join(' '),
        words.sublist(n).join(' '),
        n,
      ));
    }
    return out;
  }

  /// Wie weit ein aufgelöster Ortsname greift.
  double _radiusFor(String? kind) {
    return switch (kind) {
      'city' => 10000,
      'town' => 8000,
      'village' => 4000,
      'hamlet' => 1500,
      'county' || 'state' || 'country' => 30000,
      'district' || 'suburb' || 'borough' => 3000,
      'locality' => 1500,
      _ => 2000,
    };
  }

  Future<List<SearchResult>> _request({
    required String query,
    GeoPoint? near,
    required int limit,
    GeoBounds? bbox,
    bool placeOnly = false,
  }) async {
    final params = <String, String>{
      'q': query,
      'limit': '$limit',
      'lang': 'de',
    };
    if (near != null) {
      params['lat'] = near.lat.toStringAsFixed(5);
      params['lon'] = near.lon.toStringAsFixed(5);
    }
    if (bbox != null) {
      params['bbox'] =
          '${bbox.west},${bbox.south},${bbox.east},${bbox.north}';
    }

    final parts = [
      for (final entry in params.entries)
        '${Uri.encodeQueryComponent(entry.key)}='
            '${Uri.encodeQueryComponent(entry.value)}',
      if (placeOnly) ..._placeLayers.map((layer) => 'layer=$layer'),
    ];
    final uri = Uri.https('photon.komoot.io', '/api/', null)
        .replace(query: parts.join('&'));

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

    final results = features
        .map((f) => _toResult(f, near))
        .whereType<SearchResult>()
        .toList();

    final needle = _normalize(query);
    results.sort((a, b) {
      final rankA = _nameRank(a, needle);
      final rankB = _nameRank(b, needle);
      if (rankA != rankB) return rankA.compareTo(rankB);
      // Gleicher Name: die Stadt steht vor dem Dorf, dann entscheidet die
      // Nähe.
      if (rankA == 0) {
        final placeA = _placeRank(a.kind);
        final placeB = _placeRank(b.kind);
        if (placeA != placeB) return placeA.compareTo(placeB);
      }
      return (a.distanceMeters ?? double.infinity)
          .compareTo(b.distanceMeters ?? double.infinity);
    });
    return results;
  }

  /// 0 = derselbe Name in der Nähe („Burgdorf") oder ein Ortsname, der mit
  /// dem Suchwort beginnt („frankfurt" → „Frankfurt am Main"). Ortsnamen
  /// zählen auch weit weg; ein exakter Treffer eines Ladens 30 km entfernt
  /// soll die nächsten Treffer nicht verdrängen.
  int _nameRank(SearchResult result, String needle) {
    final name = _normalize(result.label);
    if (name == needle) {
      if (_isPlace(result.kind)) return 0;
      if (result.distanceMeters != null && result.distanceMeters! > 25000) {
        return 1;
      }
      return 0;
    }
    if (_isPlace(result.kind) && name.startsWith('$needle ')) return 0;
    return 1;
  }

  /// Rang innerhalb der Orte: Stadt vor Dorf, Siedlung vor Verwaltung.
  static int _placeRank(String? kind) {
    return switch (kind) {
      'city' => 0,
      'town' => 1,
      'village' || 'hamlet' => 2,
      'district' || 'borough' || 'suburb' => 3,
      'locality' => 4,
      'county' => 5,
      'state' => 6,
      'country' => 7,
      _ => 8,
    };
  }

  /// Ebenen, die einen ganzen Ort bezeichnen statt einen einzelnen Punkt.
  static bool _isPlace(String? kind) {
    return switch (kind) {
      'country' ||
      'state' ||
      'county' ||
      'city' ||
      'town' ||
      'village' ||
      'hamlet' ||
      'district' ||
      'locality' ||
      'borough' ||
      'suburb' => true,
      _ => false,
    };
  }

  /// Kleinschreibung und Umlaute vereinheitlichen, damit „Bäckerei" und
  /// „Baeckerei" gleich behandelt werden.
  static String _normalize(String input) {
    final buffer = StringBuffer();
    for (final rune in input.toLowerCase().runes) {
      switch (String.fromCharCode(rune)) {
        case 'ä':
          buffer.write('a');
        case 'ö':
          buffer.write('o');
        case 'ü':
          buffer.write('u');
        case 'ß':
          buffer.write('ss');
        case 'é' || 'è' || 'ê':
          buffer.write('e');
        case 'á' || 'à' || 'â':
          buffer.write('a');
        case 'ó' || 'ò' || 'ô':
          buffer.write('o');
        default:
          buffer.writeCharCode(rune);
      }
    }
    return buffer.toString().trim();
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
    final osmKey = props['osm_key'] as String?;
    final osmValue = props['osm_value'] as String?;
    final point = GeoPoint(lat, lon);

    return SearchResult(
      label: label,
      subtitle: subtitleParts.isEmpty ? null : subtitleParts.join(' · '),
      point: point,
      categoryId: categoryFromOsm(osmKey, osmValue),
      source: 'photon',
      sourceRef: osmType != null && osmId != null ? 'osm:$osmType/$osmId' : null,
      distanceMeters: near == null ? null : distanceMeters(near, point),
      // Photon nennt Stadt und Dorf beide `city`; erst `osm_value`
      // unterscheidet sie.
      kind: osmKey == 'place' && osmValue != null
          ? osmValue
          : props['type'] as String?,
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

class _Candidate {
  const _Candidate(this.text, this.rest, this.words);

  final String text;
  final String rest;
  final int words;
}

class _Scope {
  const _Scope({
    required this.rest,
    required this.point,
    required this.label,
    required this.radiusMeters,
  });

  final String rest;
  final GeoPoint point;
  final String label;
  final double radiusMeters;
}

class SearchException implements Exception {
  SearchException(this.message);

  final String message;

  @override
  String toString() => message;
}
