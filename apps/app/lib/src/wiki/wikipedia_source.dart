import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:open_maps_core/open_maps_core.dart';

import '../language.dart';

/// Wikipedia über die Geosuche: Artikel im Umkreis, Einleitung als Text.
/// Ein Aufruf, Ergebnis je Punkt gecacht.
class WikipediaSource implements WikiSource {
  WikipediaSource({http.Client? client}) : _client = client ?? http.Client();

  static String get _host => '${Language.code}.wikipedia.org';
  final http.Client _client;
  final Map<String, List<WikiArticle>> _cache = {};

  @override
  Future<List<WikiArticle>> near(
    GeoPoint point, {
    String? name,
    double radiusMeters = 600,
    int limit = 3,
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
      'prop': 'extracts|pageimages|coordinates',
      'exintro': '1',
      'explaintext': '1',
      'exlimit': 'max',
      'piprop': 'thumbnail',
      'pithumbsize': '320',
      'redirects': '1',
      'format': 'json',
      'origin': '*',
    });

    try {
      final response = await _client
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return const [];
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map) return const [];

      final pages = data['query']?['pages'];
      if (pages is! Map) {
        _cache[key] = const [];
        return const [];
      }

      final needle = normalizeSearchText(name ?? '');

      // Reine Geosuche liefert auch das Nachbargebäude. Nicht wegwerfen,
      // sondern als Nachbar kennzeichnen: „Wikipedia in der Nähe“ zeigt zuerst
      // die Treffer zum Ortsnamen und füllt auf Wunsch mit den nächstgelegenen
      // Nachbarartikeln auf.
      final articles = pages.values
          .map((page) => _toArticle(page, point, name))
          .whereType<WikiArticle>()
          .toList();

      // Erst was den Ortsnamen trägt, dann was exakt heißt, dann Wortanfang,
      // dann der Rest nach Nähe.
      articles.sort((a, b) {
        if (a.nameMatch != b.nameMatch) return a.nameMatch ? -1 : 1;
        final rankA = _titleRank(a.title, needle);
        final rankB = _titleRank(b.title, needle);
        if (rankA != rankB) return rankA.compareTo(rankB);
        return (a.distanceMeters ?? double.infinity)
            .compareTo(b.distanceMeters ?? double.infinity);
      });

      final result = articles.take(limit).toList(growable: false);
      _cache[key] = result;
      return result;
    } catch (_) {
      return const [];
    }
  }

  WikiArticle? _toArticle(Object? page, GeoPoint origin, String? name) {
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

    return WikiArticle(
      title: title,
      extract: extract.trim(),
      url: 'https://$_host/wiki/'
          '${Uri.encodeComponent(title.replaceAll(' ', '_'))}',
      thumbnailUrl: thumbUrl,
      point: point,
      distanceMeters: point == null ? null : distanceMeters(origin, point),
      nameMatch: name == null || name.trim().isEmpty
          ? true
          : _relevant(name, title),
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
