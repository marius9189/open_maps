import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:open_maps_core/open_maps_core.dart';

import '../config/services.dart';
import '../language.dart';

/// Photon: öffentliche Adress- und POI-Suche, kein Key.
///
/// Enthält der Suchtext einen Ortsnamen („Apotheke Linden"), wird der Ort
/// zuerst aufgelöst und der Rest in seinem Umkreis gesucht. Sonst entscheidet
/// in der Region die Namensgüte und außerhalb nur noch exakt oder nicht.
/// Später ersetzt ein Meilisearch-Adapter dieselbe Schnittstelle.
class PhotonSearch implements SearchProvider {
  PhotonSearch({http.Client? client, Services? services})
      : _client = client ?? http.Client(),
        services = services ?? Services();

  final http.Client _client;
  final Services services;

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
    // Schon hier vereinheitlichen: Photon behandelt „Bull's“ und „bulls“
    // sonst verschieden.
    final text = normalizeSearchText(query);
    if (text.length < 2) return const SearchOutcome([]);

    // Adresse: Photon zerlegt sie selbst in Straße, Hausnummer, PLZ und Ort.
    // Ohne das macht die freie Suche aus „19 30159 hannover" zuerst einen
    // Ortsnamen und liefert Läden statt der Hausadresse.
    final address = tags == null ? parseSearchAddress(query) : null;
    if (address != null) {
      try {
        final results = await _structured(
          address,
          near: near,
          limit: limit,
          bbox: within,
        );
        if (results.isNotEmpty) {
          return SearchOutcome(results, isAddress: true);
        }
      } catch (_) {
        // Älterer Spiegel ohne `/structured`, Netz- oder CORS-Fehler:
        // Freitext wie bisher.
      }
    }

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
      // Die Oberfläche beschriftet den Ausschnitt selbst; der Treffer hier
      // ist kein aufgelöster Ortsname.
      return SearchOutcome(results, isAddress: address != null);
    }

    final scope = address == null ? await _resolveScope(text, near) : null;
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
    if (results.isNotEmpty || tags != null) {
      return SearchOutcome(results, isAddress: address != null);
    }

    // Nichts gefunden: mit einem kürzeren Wortanfang suchen und lokal nach
    // Ähnlichkeit filtern. Das fängt Tippfehler ab, ohne einen eigenen Index
    // zu brauchen.
    if (text.length >= 4) {
      final prefix = text.substring(0, math.max(3, text.length - 1));
      final pool = await _request(
        query: prefix,
        near: near,
        limit: 20,
        rank: true,
      );
      final needle = normalizeSearchText(text);
      final fuzzy = pool
          .where(
            (result) => _closeEnough(normalizeSearchText(result.label), needle),
          )
          .take(limit)
          .toList();
      if (fuzzy.isNotEmpty) {
        return SearchOutcome(fuzzy, isAddress: address != null);
      }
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
    final words = text
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.length < 2) return const [];
    final out = <_Candidate>[];

    // Suffixe, längste zuerst: „Bäckerei am Steintor" → „am Steintor".
    for (var n = 3; n >= 1; n--) {
      if (words.length <= n) continue;
      out.add(
        _Candidate(
          words.sublist(words.length - n).join(' '),
          words.sublist(0, words.length - n).join(' '),
          n,
        ),
      );
    }
    // Präfixe: „Linden Apotheke" → „Linden".
    for (var n = 3; n >= 1; n--) {
      if (words.length <= n) continue;
      out.add(
        _Candidate(
          words.sublist(0, n).join(' '),
          words.sublist(n).join(' '),
          n,
        ),
      );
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

  /// Eine Anfrage je Schreibvariante, ein gemeinsames Ranking. Photon kennt
  /// keine Synonyme: „hochschulsport göttingen" findet dort nichts, weil die
  /// Einrichtung „Uni-Sportzentrum" heißt.
  Future<List<SearchResult>> _request({
    required String query,
    GeoPoint? near,
    required int limit,
    GeoBounds? bbox,
    List<String>? tags,
    bool placeOnly = false,
    bool rank = true,
  }) {
    final variants = searchVariants(query);
    return _requestAll(
      queries: variants.isEmpty ? [normalizeSearchText(query)] : variants,
      near: near,
      limit: limit,
      bbox: bbox,
      tags: tags,
      placeOnly: placeOnly,
      rank: rank,
    );
  }

  Future<List<SearchResult>> _requestAll({
    required List<String> queries,
    GeoPoint? near,
    required int limit,
    GeoBounds? bbox,
    List<String>? tags,
    bool placeOnly = false,
    bool rank = true,
  }) async {
    // Photon setzt globale Namensgleiche nach oben; ein Teilname in der Nähe
    // steht dort weit hinten („Zentrum für Hochschulsport" auf Platz 15 für
    // „hochschulsport"). Deshalb einen größeren Vorrat holen und selbst auf
    // `limit` kürzen.
    final pool = rank ? math.min(limit * 3, 50) : limit;
    final batches = await Future.wait([
      for (final query in queries)
        _fetch(
          query: query,
          near: near,
          limit: pool,
          bbox: bbox,
          tags: tags,
          placeOnly: placeOnly,
        ),
    ]);

    final results = [for (final batch in batches) ...batch];
    final needles = [for (final query in queries) normalizeSearchText(query)];

    results.sort((a, b) {
      if (rank) {
        final rankA = _rank(a, needles);
        final rankB = _rank(b, needles);
        if (rankA != rankB) return rankA.compareTo(rankB);
        // Gleicher Name: die Stadt steht vor dem Dorf.
        if (rankA == 0) {
          final placeA = _placeRank(a.kind);
          final placeB = _placeRank(b.kind);
          if (placeA != placeB) return placeA.compareTo(placeB);
        }
      }
      // Innerhalb gleicher Rangstufe entscheidet die Nähe.
      return (a.distanceMeters ?? double.infinity).compareTo(
        b.distanceMeters ?? double.infinity,
      );
    });

    return dedupeSearchResults(results).take(limit).toList();
  }

  Future<List<SearchResult>> _fetch({
    required String query,
    GeoPoint? near,
    required int limit,
    GeoBounds? bbox,
    List<String>? tags,
    bool placeOnly = false,
  }) async {
    final params = <String, String>{
      'q': query,
      'limit': '$limit',
      'lang': Language.code,
    };
    if (near != null) {
      params['lat'] = near.lat.toStringAsFixed(5);
      params['lon'] = near.lon.toStringAsFixed(5);
    }
    if (bbox != null) {
      params['bbox'] = '${bbox.west},${bbox.south},${bbox.east},${bbox.north}';
    }

    final parts = [
      for (final entry in params.entries)
        '${Uri.encodeQueryComponent(entry.key)}='
            '${Uri.encodeQueryComponent(entry.value)}',
      if (placeOnly) ..._placeLayers.map((layer) => 'layer=$layer'),
      if (tags != null)
        for (final tag in tags) 'osm_tag=${Uri.encodeQueryComponent(tag)}',
    ];
    final uri = Uri.parse('${services.photonBase}/api/')
        .replace(query: parts.join('&'));

    return _get(uri, near);
  }

  /// Fragt Photons strukturierte Adresssuche. Sie liefert statt einer
  /// Ähnlichkeitsliste die Hausadresse selbst; Photon wählt bei mehreren
  /// Kandidaten („166“, „166a“, „166b“) sonst das nächstgelegene, nicht das
  /// gefragte. Deshalb bleibt nur die exakte Hausnummer übrig, wenn es sie
  /// gibt, und gleiche Adressen erscheinen einmal.
  Future<List<SearchResult>> _structured(
    SearchAddress address, {
    GeoPoint? near,
    required int limit,
    GeoBounds? bbox,
  }) async {
    final params = <String, String>{
      'street': address.street,
      'housenumber': address.housenumber,
      'limit': '${math.min(limit * 2, 50)}',
      'lang': Language.code,
    };
    if (address.postcode != null) params['postcode'] = address.postcode!;
    if (address.city != null) params['city'] = address.city!;
    if (near != null) {
      params['lat'] = near.lat.toStringAsFixed(5);
      params['lon'] = near.lon.toStringAsFixed(5);
    }
    if (bbox != null) {
      params['bbox'] = '${bbox.west},${bbox.south},${bbox.east},${bbox.north}';
    }

    final uri = Uri.parse('${services.photonBase}/structured')
        .replace(queryParameters: params);
    var results = await _get(uri, near, preferAddress: true);

    final wanted = normalizeSearchText(address.label);
    final exact = results
        .where((result) => normalizeSearchText(result.label) == wanted)
        .toList();
    if (exact.isNotEmpty) results = exact;

    results.sort(
      (a, b) => (a.distanceMeters ?? double.infinity).compareTo(
        b.distanceMeters ?? double.infinity,
      ),
    );
    return dedupeSearchResults(results).take(limit).toList();
  }

  Future<List<SearchResult>> _get(
    Uri uri,
    GeoPoint? near, {
    bool preferAddress = false,
  }) async {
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
        .map(
          (feature) =>
              photonFeatureResult(feature, near, preferAddress: preferAddress),
        )
        .whereType<SearchResult>()
        .toList();
  }

  /// Wie weit „in der Nähe" reicht. Innerhalb davon schlägt ein Teilname den
  /// gleich guten Namen weiter weg – ein „Zentrum für Hochschulsport" vor der
  /// Haustür also ein „Hochschulsport" am anderen Ende der Republik.
  static const _regionMeters = 25000.0;

  /// Rang für die Trefferliste: in der Region zählt zuerst die Namensgüte,
  /// außerhalb nur noch exakt oder nicht. Ein Ortsname steht immer oben, auch
  /// weit weg – sonst verdrängt eine Straße die gesuchte Stadt.
  /// 0 = exakter Name (Ort oder in der Region), 1 = Wortanfang in der Region,
  /// 2 = Teilname in der Region, 3 = exakt/Wortanfang weiter weg,
  /// 4 = Teilname weiter weg, 5 = kein Namenstreffer.
  /// Geprüft wird gegen alle Varianten; die beste zählt.
  int _rank(SearchResult result, List<String> needles) {
    var best = 5;
    for (final needle in needles) {
      final rank = _rankOne(result, needle);
      if (rank < best) best = rank;
      if (best == 0) break;
    }
    return best;
  }

  int _rankOne(SearchResult result, String needle) {
    if (needle.isEmpty) return 5;
    final name = normalizeSearchText(result.label);
    final distance = result.distanceMeters;
    final near = distance == null || distance <= _regionMeters;
    if (name == needle) {
      return near || _isPlace(result.kind) ? 0 : 3;
    }
    if (_isPlace(result.kind) && name.startsWith('$needle ')) return 0;
    if (name.startsWith(needle)) return near ? 1 : 3;
    if (name.contains(needle)) return near ? 2 : 4;
    // Gleicher Wortstamm zählt als Teilname: „hochschule" findet
    // „Hochschulsport", „garten" das „Gartenhaus".
    if (_sharesWordPart(name, needle)) return near ? 2 : 4;
    return 5;
  }

  /// Zwei Wörter teilen sich einen Stamm, wenn sie mindestens sechs Zeichen
  /// gleich beginnen. Kürzere Stämme sind zu unscharf – „sport" steckt in
  /// halb Hannover. Eine echte Silbentrennung bräuchte ein Wörterbuch und
  /// würde mehr falsch als richtig trennen.
  static bool _sharesWordPart(String name, String needle) {
    for (final left in name.split(' ')) {
      if (left.length < 6) continue;
      for (final right in needle.split(' ')) {
        if (right.length < 6) continue;
        if (_commonPrefix(left, right) >= 6) return true;
      }
    }
    return false;
  }

  static int _commonPrefix(String a, String b) {
    final max = a.length < b.length ? a.length : b.length;
    var index = 0;
    while (index < max && a.codeUnitAt(index) == b.codeUnitAt(index)) {
      index++;
    }
    return index;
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

}

/// Ein Photon-GeoJSON-Treffer als [SearchResult]. [categoryId] überschreibt
/// die aus dem OSM-Tag abgeleitete Kategorie; [requireName] verwirft Treffer
/// ohne Namen (Kategoriensuche zeigt keine Adressen).
SearchResult? photonFeatureResult(
  dynamic feature,
  GeoPoint? near, {
  bool preferAddress = false,
  String? categoryId,
  bool requireName = false,
}) {
  if (feature is! Map) return null;
  final props = feature['properties'];
  final geometry = feature['geometry'];
  if (props is! Map || geometry is! Map) return null;
  final coords = geometry['coordinates'];
  if (coords is! List || coords.length < 2) return null;
  final lon = (coords[0] as num).toDouble();
  final lat = (coords[1] as num).toDouble();

  final name = (props['name'] as String?)?.trim();
  if (requireName && (name == null || name.isEmpty)) return null;
  final street = _joinStreet(props['street'], props['housenumber']);
  final location = [
    props['postcode'],
    props['city'],
  ].whereType<String>().join(' ');

  final label = (preferAddress && street != null)
      ? street
      : (name == null || name.isEmpty)
      ? (street ?? location)
      : name;
  if (label.isEmpty) return null;

  // Bei einer Adresssuche steht die Adresse vorn; ein Laden im Haus bleibt
  // als Zusatz, statt die Adresse zu verdrängen.
  final subtitleParts = [
    if (preferAddress && name != null && name.isNotEmpty) name,
    if (!preferAddress && name != null && name.isNotEmpty) street,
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
    categoryId: categoryId ?? categoryFromOsm(osmKey, osmValue),
    source: 'photon',
    sourceRef: osmType != null && osmId != null
        ? 'osm:$osmType/$osmId'
        : null,
    distanceMeters: near == null ? null : distanceMeters(near, point),
    // Photon nennt Stadt und Dorf beide `city`; erst `osm_value`
    // unterscheidet sie.
    kind: osmKey == 'place' && osmValue != null
        ? osmValue
        : props['type'] as String?,
    isAddress: preferAddress,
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
