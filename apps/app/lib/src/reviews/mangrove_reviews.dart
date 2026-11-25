import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:open_maps_core/open_maps_core.dart';

/// Mangrove Reviews lesen. Schreiben kommt später als zweiter Adapter
/// (`ReviewPublisher`), die Inhalte bleiben dieselben.
class MangroveReviewSource implements ReviewSource {
  MangroveReviewSource({http.Client? client, this.timeout = const Duration(seconds: 10)})
      : _client = client ?? http.Client();

  static const base = 'https://api.mangrove.reviews';
  final http.Client _client;
  final Duration timeout;
  final Map<String, _Cached> _cache = {};

  @override
  DateTime? lastFetchedAt;

  @override
  Future<List<Review>> forSubject(String geoUri) async {
    final cached = _cache[geoUri];
    if (cached != null && DateTime.now().difference(cached.at) < const Duration(hours: 24)) {
      return cached.reviews;
    }

    final uri = Uri.parse('$base/reviews')
        .replace(queryParameters: {'sub': geoUri, 'limit': '25'});
    final response = await _client
        .get(uri, headers: {'Accept': 'application/json'})
        .timeout(timeout);
    if (response.statusCode != 200) {
      throw MangroveException('Mangrove antwortet mit ${response.statusCode}');
    }
    final reviews = _parse(response.bodyBytes);
    _cache[geoUri] = _Cached(reviews, DateTime.now());
    lastFetchedAt = DateTime.now();
    return reviews;
  }

  @override
  Future<List<Review>> inBounds(GeoBounds bounds) async {
    final uri = Uri.parse('$base/reviews').replace(queryParameters: {
      'bbox': '${bounds.west},${bounds.south},${bounds.east},${bounds.north}',
      'limit': '200',
    });
    final response = await _client
        .get(uri, headers: {'Accept': 'application/json'})
        .timeout(timeout);
    if (response.statusCode != 200) {
      throw MangroveException('Mangrove antwortet mit ${response.statusCode}');
    }
    lastFetchedAt = DateTime.now();
    return _parse(response.bodyBytes);
  }

  List<Review> _parse(List<int> bytes) {
    final data = jsonDecode(utf8.decode(bytes));
    if (data is! Map) return const [];
    final items = data['reviews'];
    if (items is! List) return const [];
    return items.map(_toReview).whereType<Review>().toList();
  }

  Review? _toReview(dynamic item) {
    if (item is! Map) return null;
    final payload = item['payload'];
    if (payload is! Map) return null;
    final subject = payload['sub'];
    final rating = (payload['rating'] as num?)?.toInt();
    if (subject is! String || rating == null) return null;
    final meta = payload['metadata'] is Map ? payload['metadata'] as Map : const {};
    final author = (meta['nickname'] as String?) ?? (meta['client_id'] as String?);
    final iat = (payload['iat'] as num?)?.toInt();

    return Review(
      id: item['signature'] as String? ?? '$subject-$iat',
      subject: subject,
      rating: (rating / 20).round().clamp(0, 5),
      opinion: (payload['opinion'] as String?)?.trim(),
      createdAt: iat == null
          ? DateTime.now()
          : DateTime.fromMillisecondsSinceEpoch(iat * 1000),
      author: author,
      images: (payload['images'] as List?)?.whereType<String>().toList() ?? const [],
      license: meta['license'] as String?,
    );
  }
}

class _Cached {
  const _Cached(this.reviews, this.at);

  final List<Review> reviews;
  final DateTime at;
}

class MangroveException implements Exception {
  MangroveException(this.message);

  final String message;

  @override
  String toString() => message;
}
