import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:open_maps_core/open_maps_core.dart';

/// Holt nur die Kurzfassung (`/subject/...`) – klein genug für jede Zeile
/// der Trefferliste. Ergebnisse werden für die Sitzung gecacht.
class MangroveReviewSummarySource implements ReviewSummarySource {
  MangroveReviewSummarySource({http.Client? client})
      : _client = client ?? http.Client();

  static const base = 'https://api.mangrove.reviews';
  final http.Client _client;
  final Map<String, ReviewSummary?> _cache = {};

  @override
  Future<ReviewSummary?> forSubject(String geoUri) async {
    if (_cache.containsKey(geoUri)) return _cache[geoUri];

    try {
      final uri = Uri.parse('$base/subject/${Uri.encodeComponent(geoUri)}');
      final response = await _client
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) {
        _cache[geoUri] = null;
        return null;
      }
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map) {
        _cache[geoUri] = null;
        return null;
      }
      final count = (data['count'] as num?)?.toInt() ?? 0;
      final rating = (data['rating'] as num?)?.toDouble() ?? 0;
      if (count <= 0) {
        _cache[geoUri] = null;
        return null;
      }
      final summary = ReviewSummary(average: rating / 20, count: count);
      _cache[geoUri] = summary;
      return summary;
    } catch (_) {
      // Nicht cachen: ein Netzfehler soll beim nächsten Versuch neu laden.
      return null;
    }
  }
}
