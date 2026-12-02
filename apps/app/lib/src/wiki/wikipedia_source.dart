import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:open_maps_core/open_maps_core.dart';

import '../config/services.dart';
import '../language.dart';

/// Wikipedia über die Geosuche und die Namenssuche: Artikel im Umkreis plus
/// Artikel, deren Titel den Ortsnamen trägt (Ketten, bekannte Läden). Ergebnis
/// je Punkt und Radius gecacht.
class WikipediaSource implements WikiSource {
  WikipediaSource({http.Client? client, Services? services})
      : _client = client ?? http.Client(),
        services = services ?? Services();

  final Services services;
  final http.Client _client;

  String get _host => services.wikipediaHost(Language.code);

  /// Radien, die der Reihe nach versucht werden, bis genug Artikel da sind.
  /// Weiter als 10 km erlaubt die Geosuche der Wikipedia nicht.
  static const _widerRadii = [5000.0, 10000.0];

  final Map<String, List<WikiArticle>> _cache = {};

  @override
  Future<List<WikiArticle>> near(
    GeoPoint point, {
    String? name,
    double radiusMeters = 600,
    int limit = 3,
    bool nameSearch = true,
    String? countryCode,
  }) async {
    // Beide Wege parallel: die Geosuche findet, was Koordinaten in der Nähe
    // hat, die Namenssuche auch Ketten ohne Standort-Koordinaten.
    final results = await Future.wait<List<WikiArticle>>([
      nameSearch
          ? _byName(point, name, limit: limit, countryCode: countryCode)
          : Future.value(const <WikiArticle>[]),
      _nearby(point, name: name, radiusMeters: radiusMeters, limit: limit),
    ]);
    final named = results[0];
    final nearby = results[1];
    if (named.isEmpty) return nearby;

    // Der Artikel zum Namen selbst gehört vor die bloßen Nachbarn; doppelte
    // Titel und dasselbe Wikidata-Subjekt fallen weg.
    final seenIds = <String>{};
    final seenTitles = <String>{};
    final merged = <WikiArticle>[];
    for (final article in [...named, ...nearby]) {
      final id = article.wikidataId;
      if (id != null && !seenIds.add(id)) continue;
      if (!seenTitles.add(normalizeSearchText(article.title))) continue;
      merged.add(article);
    }
    _sort(merged, name);
    return merged.length <= limit ? merged : merged.sublist(0, limit);
  }

  /// Artikel, deren Titel den Ortsnamen trägt. Die Geosuche kennt nur, was
  /// Koordinaten in der Nähe hat – „Becker + Flöge" etwa steht nur an einer
  /// Stelle, nicht an jeder Filiale.
  ///
  /// Zuerst in der Sprache der Oberfläche. Zusätzlich in den Sprachen des
  /// Landes, aber nur, wenn dort der Name exakt gleich ist oder der Artikel
  /// an derselben Adresse liegt. Derselbe Artikel (gleiche Wikidata-Kennung)
  /// erscheint nur einmal, bevorzugt in der Sprache des Nutzers.
  Future<List<WikiArticle>> _byName(
    GeoPoint point,
    String? name, {
    required int limit,
    String? countryCode,
  }) async {
    if (name == null || name.trim().isEmpty) return const [];
    final key = '$_host|name,${point.lat.toStringAsFixed(4)},'
        '${point.lon.toStringAsFixed(4)},${Language.code},'
        '${countryCode ?? ''},$name';
    final cached = _cache[key];
    if (cached != null) return cached;

    final primary = await _searchByName(
      _host,
      point,
      name,
      limit: limit,
    );
    // Ein Fehler (Timeout, 429, Netz) darf sich nicht als „nichts gefunden"
    // festsetzen: sonst bleibt der Artikel für diese Sitzung verschwunden.
    if (primary == null) return const [];

    final extra = <WikiArticle>[];
    final extraResults = await Future.wait([
      for (final code in _countryLanguages(countryCode))
        if (code != Language.code)
          _searchByName(
            services.wikipediaHost(code),
            point,
            name,
            limit: limit,
            exactOnly: true,
          ),
    ]);
    for (final found in extraResults) {
      if (found != null) extra.addAll(found);
    }

    final merged = <WikiArticle>[];
    final seenIds = <String>{};
    final seenTitles = <String>{};
    for (final article in [...primary, ...extra]) {
      final id = article.wikidataId;
      if (id != null && !seenIds.add(id)) continue;
      if (!seenTitles.add(normalizeSearchText(article.title))) continue;
      merged.add(article);
    }

    _cache[key] = merged;
    return merged;
  }

  /// Die Sprachen des Landes. Ist kein Land bekannt (oder keins hinterlegt),
  /// bleibt es bei der Nutzersprache; zusätzlich wird Englisch als Rückfall
  /// versucht – nicht Deutsch.
  static List<String> _countryLanguages(String? countryCode) {
    if (countryCode != null && countryCode.isNotEmpty) {
      final languages = _countryLanguagesByCode[countryCode.toLowerCase()];
      if (languages != null && languages.isNotEmpty) return languages;
    }
    return Language.code == 'en' ? const [] : const ['en'];
  }

  static const _countryLanguagesByCode = <String, List<String>>{
    'de': ['de'],
    'at': ['de'],
    'ch': ['de', 'fr', 'it'],
    'li': ['de'],
    'lu': ['lb', 'fr', 'de'],
    'be': ['nl', 'fr', 'de'],
    'nl': ['nl'],
    'fr': ['fr'],
    'it': ['it'],
    'es': ['es'],
    'pt': ['pt'],
    'gb': ['en'],
    'ie': ['en', 'ga'],
    'dk': ['da'],
    'se': ['sv'],
    'no': ['no'],
    'fi': ['fi'],
    'is': ['is'],
    'pl': ['pl'],
    'cz': ['cs'],
    'sk': ['sk'],
    'hu': ['hu'],
    'si': ['sl'],
    'hr': ['hr'],
    'rs': ['sr'],
    'ro': ['ro'],
    'bg': ['bg'],
    'gr': ['el'],
    'tr': ['tr'],
    'ee': ['et'],
    'lv': ['lv'],
    'lt': ['lt'],
    'ua': ['uk'],
    'ru': ['ru'],
    'us': ['en'],
    'ca': ['en', 'fr'],
    'au': ['en'],
    'nz': ['en'],
    'jp': ['ja'],
    'cn': ['zh'],
    'br': ['pt'],
    'mx': ['es'],
    'ar': ['es'],
    'za': ['en', 'af'],
    'in': ['en', 'hi'],
  };

  /// Namenssuche bei genau einer Wikipedia. `null` heißt: Die Abfrage ist
  /// gescheitert. [exactOnly] lässt nur exakt gleiche Namen oder Artikel an
  /// derselben Adresse durch – für die Sprachen des Landes.
  Future<List<WikiArticle>?> _searchByName(
    String host,
    GeoPoint point,
    String name, {
    required int limit,
    bool exactOnly = false,
  }) async {
    final uri = Uri.https(host, '/w/api.php', {
      'action': 'query',
      'generator': 'search',
      'gsrsearch': _searchQuery(name),
      'gsrlimit': '${limit + 2}',
      'gsrnamespace': '0',
      'prop': 'extracts|pageimages|coordinates|pageprops',
      'ppprop': 'wikibase_item',
      'exintro': '1',
      'explaintext': '1',
      'exlimit': 'max',
      'piprop': 'thumbnail',
      'pithumbsize': '320',
      'format': 'json',
      'origin': '*',
    });

    final fetched = await _fetch(uri, point);
    if (fetched == null) return null;
    return fetched
        .where(
          (article) => exactOnly
              ? _sameName(name, article.title) || _sameAddress(point, article)
              : _relevant(name, article.title),
        )
        .toList(growable: false);
  }

  bool _sameName(String placeName, String title) =>
      normalizeSearchText(placeName) == normalizeSearchText(title);

  /// „An derselben Adresse": der Artikelpunkt liegt höchstens 50 m entfernt.
  bool _sameAddress(GeoPoint origin, WikiArticle article) {
    final point = article.point;
    return point != null && distanceMeters(origin, point) <= 50;
  }

  /// Geosuche, mit wachsendem Radius, bis genug Artikel beisammen sind.
  Future<List<WikiArticle>> _nearby(
    GeoPoint point, {
    String? name,
    required double radiusMeters,
    required int limit,
  }) async {
    final radii = <double>[radiusMeters];
    for (final radius in _widerRadii) {
      if (radius > radiusMeters) radii.add(radius);
    }

    var best = const <WikiArticle>[];
    for (final radius in radii) {
      final found = await _near(
        point,
        name: name,
        radiusMeters: radius,
        limit: limit,
      );
      if (found.length > best.length) best = found;
      if (best.length >= limit) break;
    }
    return best;
  }

  Future<List<WikiArticle>> _near(
    GeoPoint point, {
    String? name,
    required double radiusMeters,
    required int limit,
  }) async {
    final key = '${point.lat.toStringAsFixed(4)},'
        '${point.lon.toStringAsFixed(4)},${radiusMeters.round()},'
        '${Language.code},${name ?? ''}';
    final cached = _cache[key];
    if (cached != null) return cached;

    final uri = Uri.https(_host, '/w/api.php', {
      'action': 'query',
      'generator': 'geosearch',
      'ggscoord': '${point.lat}|${point.lon}',
      'ggsradius': '${radiusMeters.round()}',
      'ggslimit': '${limit + 5}',
      'prop': 'extracts|pageimages|coordinates|pageprops',
      'ppprop': 'wikibase_item',
      'exintro': '1',
      'explaintext': '1',
      'exlimit': 'max',
      'piprop': 'thumbnail',
      'pithumbsize': '320',
      'redirects': '1',
      'format': 'json',
      'origin': '*',
    });

    final articles = await _fetch(uri, point);
    if (articles == null) return const [];
    if (articles.isEmpty) {
      _cache[key] = const [];
      return const [];
    }
    _sort(articles, name);
    final result = articles.take(limit).toList(growable: false);
    _cache[key] = result;
    return result;
  }

  /// Eine Abfrage ausführen und die Seiten in Artikel verwandeln.
  ///
  /// `null` heißt: Die Abfrage ist gescheitert (Netz, Timeout, 429, kaputte
  /// Antwort) – das darf nicht als leerer Treffer im Zwischenspeicher landen.
  /// Eine gültige Antwort ohne Seiten ergibt dagegen `[]`.
  Future<List<WikiArticle>?> _fetch(Uri uri, GeoPoint origin) async {
    try {
      final response = await _client
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map) return null;

      final pages = data['query']?['pages'];
      if (pages is! Map) return const [];

      return pages.values
          .map((page) => _toArticle(page, origin, uri.host))
          .whereType<WikiArticle>()
          .toList();
    } catch (_) {
      return null;
    }
  }

  /// Erst was den Ortsnamen trägt, darin exakt, dann Wortanfang, dann der
  /// Rest nach Nähe.
  void _sort(List<WikiArticle> articles, String? name) {
    final needle = normalizeSearchText(name ?? '');
    final matches = name == null || name.trim().isEmpty
        ? (String _) => true
        : (String title) => _relevant(name, title);

    articles.sort((a, b) {
      final matchA = matches(a.title);
      final matchB = matches(b.title);
      if (matchA != matchB) return matchA ? -1 : 1;
      final rankA = _titleRank(a.title, needle);
      final rankB = _titleRank(b.title, needle);
      if (rankA != rankB) return rankA.compareTo(rankB);
      return (a.distanceMeters ?? double.infinity)
          .compareTo(b.distanceMeters ?? double.infinity);
    });
  }

  /// Der Suchtext ohne Zeichen, die die Wikipedia-Suche als Operatoren liest.
  /// Sonst zählt etwa das `+` in „becker + flöge" als Pflicht-Wort und der
  /// gesuchte Titel rutscht nach unten.
  static String _searchQuery(String name) =>
      name.replaceAll(_searchOperators, ' ').replaceAll(_spaces, ' ').trim();

  static final _searchOperators = RegExp(r'[+\-!(){}<>"~*?:\\/|&]');
  static final _spaces = RegExp(r'\s+');

  WikiArticle? _toArticle(Object? page, GeoPoint origin, String host) {
    if (page is! Map) return null;
    final title = page['title'];
    final extract = page['extract'];
    if (title is! String || title.isEmpty) return null;
    if (extract is! String || extract.trim().isEmpty) return null;

    GeoPoint? point;
    final coords = page['coordinates'];
    if (coords is List && coords.isNotEmpty && coords.first is Map) {
      final first = coords.first as Map;
      final lat = first['lat'];
      final lon = first['lon'];
      if (lat is num && lon is num) {
        point = GeoPoint(lat.toDouble(), lon.toDouble());
      }
    }

    final thumbnail = page['thumbnail'];
    final thumbUrl = thumbnail is Map ? thumbnail['source'] as String? : null;
    final props = page['pageprops'];
    final wikidataId =
        props is Map ? props['wikibase_item'] as String? : null;

    return WikiArticle(
      title: title,
      extract: extract.trim(),
      url: 'https://$host/wiki/'
          '${Uri.encodeComponent(title.replaceAll(' ', '_'))}',
      thumbnailUrl: thumbUrl,
      point: point,
      distanceMeters: point == null ? null : distanceMeters(origin, point),
      wikidataId: wikidataId,
    );
  }

  int _titleRank(String title, String needle) {
    if (needle.isEmpty) return 1;
    final normalized = normalizeSearchText(title);
    if (normalized == needle) return 0;
    if (normalized.contains(needle)) return 1;
    return 2;
  }

  /// Gehört der Artikel zum Ort? Entweder steht der Ortsname im Titel (oder
  /// umgekehrt), oder beide teilen ein aussagekräftiges Wort. „Bull's
  /// Kitchen" und „Altenburgisches Palais" teilen nichts – der Palais-Artikel
  /// ist nur der Nachbar.
  bool _relevant(String placeName, String title) {
    final place = normalizeSearchText(placeName);
    final article = normalizeSearchText(title);
    if (place.isEmpty) return false;
    if (article.contains(place) || place.contains(article)) return true;

    final placeWords = _words(place);
    final titleWords = _words(article);
    return placeWords.intersection(titleWords).isNotEmpty;
  }

  static const _stopWords = {
    'der', 'die', 'das', 'den', 'dem', 'des', 'am', 'an', 'im', 'in', 'auf',
    'bei', 'zum', 'zur', 'und', 'von', 'vor', 'mit', 'stadt', 'haus',
    'gasse', 'straße', 'strasse', 'platz', 'weg', 'ecke',
  };

  Set<String> _words(String normalized) => normalized
      .split(RegExp(r'[^a-z0-9]+'))
      .where((word) => word.length >= 4 && !_stopWords.contains(word))
      .toSet();
}
