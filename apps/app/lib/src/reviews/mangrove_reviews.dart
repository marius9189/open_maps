import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:open_maps_core/open_maps_core.dart';

import '../config/services.dart';
import 'review_events.dart';

/// Die eigenen Bewertungen bei Mangrove abrufen: alles, was mit dem eigenen
/// öffentlichen Schlüssel unterschrieben wurde – auch von einem anderen Gerät
/// oder aus einer anderen App. Nur zum Lesen; die Kennung genügt, der private
/// Teil wird dafür nicht gebraucht.
abstract interface class OwnReviewSource {
  Future<List<Review>> byKey(String kid);

  /// Löschvermerke: Kennung der ursprünglichen Bewertung → Zeitpunkt.
  /// Mangrove behält sie, wenn die Bewertung längst weg ist.
  Future<Map<String, DateTime>> deletionsByKey(String kid);
}

/// Eine Quelle, die auch die eigenen Bewertungen liefern kann.
OwnReviewSource? ownReviewSourceOf(Object? source) =>
    source is OwnReviewSource ? source : null;

/// Mangrove Reviews lesen. Schreiben kommt später als zweiter Adapter
/// (`ReviewPublisher`), die Inhalte bleiben dieselben.
class MangroveReviewSource implements ReviewSource, ReviewCacheInvalidator, OwnReviewSource {
  MangroveReviewSource({
    http.Client? client,
    Services? services,
    this.timeout = const Duration(seconds: 10),
  })  : _client = client ?? http.Client(),
        services = services ?? Services();

  final Services services;
  final http.Client _client;
  final Duration timeout;
  final Map<String, _Cached> _cache = {};

  @override
  DateTime? lastFetchedAt;

  /// Nach einem eigenen Schreiben: der zwischengespeicherte Stand dieses
  /// Subjekts ist überholt.
  @override
  void invalidate(String geoUri) => _cache.remove(_key(geoUri));

  /// Der Host gehört in den Schlüssel: nach einem Wechsel in den Einstellungen
  /// darf der alte Server nicht aus dem Zwischenspeicher antworten.
  String _key(String geoUri) => '${services.mangroveBase}|$geoUri';

  @override
  Future<List<Review>> byKey(String kid) async {
    // `limit` hoch: die eigenen Bewertungen sollen vollständig ankommen.
    final data = await _get({
      'kid': kid,
      'limit': '1000',
      'examples': 'true',
    });
    return _parseReviews(data);
  }

  @override
  Future<Map<String, DateTime>> deletionsByKey(String kid) async {
    final data = await _get({
      'kid': kid,
      'action': 'delete',
      'limit': '1000',
      'examples': 'true',
    });
    final items = data['reviews'];
    if (items is! List) return const {};

    final deleted = <String, DateTime>{};
    for (final item in items) {
      if (item is! Map) continue;
      final payload = item['payload'];
      if (payload is! Map) continue;
      final subject = payload['sub'];
      if (subject is! String || !subject.startsWith('urn:maresi:')) continue;
      final iat = (payload['iat'] as num?)?.toInt();
      deleted[subject.substring('urn:maresi:'.length)] = iat == null
          ? DateTime.now().toUtc()
          : DateTime.fromMillisecondsSinceEpoch(iat * 1000, isUtc: true);
    }
    return deleted;
  }

  /// Eine Abfrage an `/reviews`, die einen Fehler meldet statt leer zu bleiben.
  Future<Map<String, dynamic>> _get(Map<String, String> query) async {
    final uri = services.mangrove('/reviews', query);
    final response = await _client
        .get(uri, headers: {'Accept': 'application/json'})
        .timeout(timeout);
    if (response.statusCode != 200) {
      throw MangroveException('Mangrove antwortet mit ${response.statusCode}');
    }
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    return data is Map ? data.cast<String, dynamic>() : const {};
  }

  @override
  Future<List<Review>> forSubject(String geoUri) async {
    final key = _key(geoUri);
    final cached = _cache[key];
    if (cached != null && DateTime.now().difference(cached.at) < const Duration(hours: 24)) {
      return cached.reviews;
    }

    final reviews = _parseReviews(await _get({'sub': geoUri, 'limit': '25'}));
    _cache[key] = _Cached(reviews, DateTime.now());
    lastFetchedAt = DateTime.now();
    return reviews;
  }

  @override
  Future<List<Review>> inBounds(GeoBounds bounds) async {
    final reviews = _parseReviews(await _get({
      'bbox': '${bounds.west},${bounds.south},${bounds.east},${bounds.north}',
      'limit': '200',
    }));
    lastFetchedAt = DateTime.now();
    return reviews;
  }

  List<Review> _parseReviews(Map<dynamic, dynamic> data) {
    final items = data['reviews'];
    if (items is! List) return const [];
    final records = items.whereType<Map>().toList()
      // Die jüngste Fassung gewinnt: Änderungen hängen als eigene Datensätze
      // an derselben Kennung.
      ..sort((a, b) => _iatOf(a).compareTo(_iatOf(b)));
    // Kennung der ursprünglichen Bewertung → Geo-Subjekt. Eine Änderung nennt
    // ihr Ziel nur als `urn:maresi:<kennung>`, nicht als Ort.
    final subjects = <String, String>{};
    for (final item in records) {
      final payload = item['payload'];
      if (payload is! Map) continue;
      final sub = payload['sub'];
      final signature = item['signature'];
      if (sub is String &&
          signature is String &&
          !sub.startsWith('urn:maresi:')) {
        subjects[signature] = sub;
      }
    }
    return records
        .map((item) => _toReview(item, subjects))
        .whereType<Review>()
        .toList();
  }

  static int _iatOf(Map item) {
    final payload = item['payload'];
    return payload is Map ? ((payload['iat'] as num?)?.toInt() ?? 0) : 0;
  }

  Review? _toReview(Map item, Map<String, String> subjects) {
    final payload = item['payload'];
    if (payload is! Map) return null;
    // Löschvermerke stehen in `deletionsByKey`; als Bewertung sind sie keine.
    if (payload['action'] == 'delete') return null;
    var subject = payload['sub'];
    var signature = item['signature'];
    if (subject is String && subject.startsWith('urn:maresi:')) {
      final original = subject.substring('urn:maresi:'.length);
      subject = subjects[original];
      signature = original;
    }
    final rating = (payload['rating'] as num?)?.toInt();
    if (subject is! String || rating == null) return null;
    final meta = payload['metadata'] is Map ? payload['metadata'] as Map : const {};
    // Ohne Nickname ist der Autor unbekannt. `client_id` ist die Herkunft der
    // schreibenden App und kein Name – sie gehört nicht an die Bewertung.
    final nickname = (meta['nickname'] as String?)?.trim();
    final author = nickname == null || nickname.isEmpty ? null : nickname;
    final iat = (payload['iat'] as num?)?.toInt();

    return Review(
      id: signature is String ? signature : '$subject-$iat',
      subject: subject,
      rating: ratingToStars(rating),
      opinion: (payload['opinion'] as String?)?.trim(),
      createdAt: iat == null
          ? DateTime.now()
          : DateTime.fromMillisecondsSinceEpoch(iat * 1000),
      author: author,
      images: ReviewImage.listFromJson(payload['images']),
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
