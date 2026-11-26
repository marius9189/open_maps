import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:open_maps_core/open_maps_core.dart';

/// Photon: öffentliche Adress- und POI-Suche, kein Key.
///
/// Enthält der Suchtext einen Ortsnamen („Apotheke Linden"), wird der Ort
/// zuerst aufgelöst und der Rest in seinem Umkreis gesucht. Innerhalb eines
/// Gebiets entscheidet die Nähe; ohne Gebiet zählt zuerst der Name.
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
    List<String>? tags,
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
        tags: tags,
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
        tags: tags,
        rank: false,
      );
      if (scoped.isNotEmpty) {
        return SearchOutcome(scoped, scopeLabel: scope.label);
      }
      // Im Umkreis nichts gefunden: lieber weitersuchen als leer bleiben.
    }

    final results = await _request(
      query: text,
      near: near,
      limit: limit,
      tags: tags,
      rank: true,
    );
    if (results.isNotEmpty || tags != null) return SearchOutcome(results);

    // Nichts gefunden: erst Umlaute vereinfachen, dann mit einem kürzeren
    // Wortanfang suchen und lokal nach Ähnlichkeit filtern. Das fängt
    // Tippfehler ab, ohne einen eigenen Index zu brauchen.
    final folded = _fold(text);
    if (folded != text) {
      final retry = await _request(
        query: folded,
        near: near,
        limit: limit,
        rank: true,
      );
      if (retry.isNotEmpty) return SearchOutcome(retry);
    }

    if (text.length >= 4) {
      final prefix = text.substring(0, math.max(3, text.length - 1));
      final pool = await _request(
        query: prefix,
        near: near,
        limit: 20,
        rank: true,
      );
      final needle = _normalize(text);
      final fuzzy = pool
          .where((result) => _closeEnough(_normalize(result.label), needle))
          .take(limit)
          .toList();
      if (fuzzy.isNotEmpty) return SearchOutcome(fuzzy);
    }

    return const SearchOutcome([]);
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
    List<String>? tags,
    bool placeOnly = false,
    bool rank = true,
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
      if (tags != null)
        for (final tag in tags) 'osm_tag=${Uri.encodeQueryComponent(tag)}',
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
      if (rank) {
        final rankA = _nameRank(a, needle);
        final rankB = _nameRank(b, needle);
        if (rankA != rankB) return rankA.compareTo(rankB);
        // Gleicher Name: die Stadt steht vor dem Dorf.
        if (rankA == 0) {
          final placeA = _placeRank(a.kind);
          final placeB = _placeRank(b.kind);
          if (placeA != placeB) return placeA.compareTo(placeB);
        }
      }
      // Innerhalb gleicher Namensgüte entscheidet die Nähe.
      return (a.distanceMeters ?? double.infinity)
          .compareTo(b.distanceMeters ?? double.infinity);
    });

    return _dedupe(results);
  }

  /// Dieselbe Stelle, derselbe Name: nur einmal zeigen. Photon liefert Ort
  /// und Grenzobjekt getrennt.
  List<SearchResult> _dedupe(List<SearchResult> sorted) {
    final kept = <SearchResult>[];
    for (final result in sorted) {
      final name = _normalize(result.label);
      final duplicate = kept.any(
        (other) =>
            _normalize(other.label) == name &&
            distanceMeters(other.point, result.point) < 150,
      );
      if (!duplicate) kept.add(result);
    }
    return kept;
  }

  /// 0 = exakt (Orte auch weit weg), 1 = beginnt mit dem Suchwort,
  /// 2 = enthält es, 3 = Rest. Ein exakter Name eines Ladens 30 km weit weg
  /// soll die nächste Fundstelle nicht verdrängen.
  int _nameRank(SearchResult result, String needle) {
    if (needle.isEmpty) return 3;
    final name = _normalize(result.label);
    final distance = result.distanceMeters;
    if (name == needle &&
        (_isPlace(result.kind) || distance == null || distance <= 25000)) {
      return 0;
    }
    if (_isPlace(result.kind) && name.startsWith('$needle ')) return 0;
    if (name.startsWith(needle)) return 1;
    if (name.contains(needle)) return 2;
    return 3;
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
  static String _normalize(String input) => _fold(input).trim();

  static String _fold(String input) {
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
    return buffer.toString();
  }

  /// Grobe Ähnlichkeit: höchstens zwei Buchstaben Unterschied, damit ein
  /// Tippfehler nicht die ganze Suche killt.
  bool _closeEnough(String candidate, String needle) {
    if (candidate.contains(needle)) return true;
    final maxDistance = needle.length <= 5 ? 1 : 2;
    return _editDistance(candidate, needle, maxDistance) <= maxDistance;
  }

  int _editDistance(String a, String b, int max) {
    if ((a.length - b.length).abs() > max) return max + 1;
    var previous = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final current = List<int>.filled(b.length + 1, 0);
      current[0] = i;
      var rowMin = current[0];
      for (var j = 1; j <= b.length; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        current[j] = math.min(
          math.min(current[j - 1] + 1, previous[j] + 1),
          previous[j - 1] + cost,
        );
        if (current[j] < rowMin) rowMin = current[j];
      }
      if (rowMin > max) return max + 1;
      previous = current;
    }
    return previous[b.length];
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
