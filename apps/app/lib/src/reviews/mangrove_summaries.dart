import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:open_maps_core/open_maps_core.dart';

import '../config/services.dart';
import 'review_events.dart';

/// Holt nur die Kurzfassung (`/subject/...`) – klein genug für jede Zeile
/// der Trefferliste. Ergebnisse werden für die Sitzung gecacht.
///
/// Ein eigenes Schreiben ist bei Mangrove sofort sichtbar (gemessen 2026-11-26:
/// Liste und Durchschnitt rund eine Sekunde nach dem Einreichen, nach dem
/// Löschen ebenso). Deshalb genügt es, den Zwischenspeicher zu verwerfen –
/// danach holt die nächste Ansicht den neuen Stand.
class MangroveReviewSummarySource implements ReviewSummarySource, ReviewCacheInvalidator {
  MangroveReviewSummarySource({
    http.Client? client,
    Services? services,
  })  : _client = client ?? http.Client(),
        services = services ?? Services();

  final Services services;
  final http.Client _client;
  final Map<String, ReviewSummary?> _cache = {};

  /// Nach einem eigenen Schreiben: der zwischengespeicherte Stand dieses
  /// Subjekts ist überholt.
  @override
  void invalidate(String geoUri) => _cache.remove(_key(geoUri));

  /// Der Host gehört in den Schlüssel: nach einem Wechsel in den Einstellungen
  /// darf der alte Server nicht aus dem Zwischenspeicher antworten.
  String _key(String geoUri) => '${services.mangroveBase}|$geoUri';

  @override
  Future<ReviewSummary?> forSubject(String geoUri) async {
    final key = _key(geoUri);
    if (_cache.containsKey(key)) return _cache[key];

    try {
      final uri = services.mangrove('/subject/${Uri.encodeComponent(geoUri)}');
      final response = await _client
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) {
        // Kein Cache: ein 429 oder 500 ist keine Aussage über den Ort, und
        // eine zwischengespeicherte Leere bliebe sonst für die ganze Sitzung.
        return null;
      }
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map) return null;
      final count = (data['count'] as num?)?.toInt() ?? 0;
      final rating = (data['rating'] as num?)?.toDouble() ?? 0;
      if (count <= 0) {
        _cache[key] = null;
        return null;
      }
      final summary = ReviewSummary(
        average: ratingToStars(rating.round()),
        count: count,
      );
      _cache[key] = summary;
      return summary;
    } catch (_) {
      // Nicht cachen: ein Netzfehler soll beim nächsten Versuch neu laden.
      return null;
    }
  }
}
