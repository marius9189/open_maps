import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_maps/src/reviews/mangrove_reviews.dart';
import 'package:open_maps_core/open_maps_core.dart';

/// Eine Antwort mit einem Datensatz; `signature` ist die Kennung genau dieses
/// Datensatzes, `sub` das Subjekt in seinem Inhalt.
Map<String, Object?> _record({
  required String signature,
  required String sub,
  required int rating,
  required int iat,
  String? action,
  List<Object?>? images,
}) =>
    {
      'signature': signature,
      'payload': {
        'sub': sub,
        'rating': rating,
        'iat': iat,
        'action': ?action,
        'images': ?images,
        'metadata': {'license': 'CC-BY-4.0'},
      },
    };

void main() {
  test('eine Änderung bekommt Ort und Kennung der ursprünglichen Bewertung',
      () async {
    final client = MockClient((request) async {
      return http.Response.bytes(
        utf8.encode(jsonEncode({
          'reviews': [
            _record(
              signature: 'ORIGINAL',
              sub: 'geo:52.37,9.73?q=B%C3%A4ckerei',
              rating: 80,
              iat: 100,
            ),
            // Änderung: nennt nur `urn:maresi:<kennung>`, nicht den Ort.
            _record(
              signature: 'EDIT',
              sub: 'urn:maresi:ORIGINAL',
              rating: 40,
              iat: 200,
            ),
            // Löschvermerk: gehört zu deletionsByKey, nicht in die Liste.
            _record(
              signature: 'GONE',
              sub: 'urn:maresi:ORIGINAL',
              rating: 40,
              iat: 300,
              action: 'delete',
            ),
          ],
        })),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final reviews = await MangroveReviewSource(client: client).byKey('kid');

    expect(reviews, hasLength(2));
    for (final review in reviews) {
      expect(review.subject, 'geo:52.37,9.73?q=B%C3%A4ckerei');
      expect(review.id, 'ORIGINAL');
      expect(review.subject.startsWith('urn:maresi:'), isFalse);
    }
    // Die jüngere Fassung steht hinten.
    expect(reviews.last.rating, ratingToStars(40));
  });

  test('Bilder einer Bewertung kommen mit Adresse und Alternativtext', () async {
    final client = MockClient((request) async {
      return http.Response.bytes(
        utf8.encode(jsonEncode({
          'reviews': [
            _record(
              signature: 'MIT-BILD',
              sub: 'geo:52.37,9.73?q=B%C3%A4ckerei',
              rating: 80,
              iat: 100,
              images: [
                {
                  'src': 'https://files.mangrove.reviews/hash',
                  'label': 'Theke',
                },
              ],
            ),
          ],
        })),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final reviews =
        await MangroveReviewSource(client: client).forSubject('geo:52.37,9.73');

    expect(reviews.single.images, const [
      ReviewImage(src: 'https://files.mangrove.reviews/hash', label: 'Theke'),
    ]);
  });

  test('Löschvermerke werden als Kennung mit Zeitpunkt gelesen', () async {
    final client = MockClient((request) async {
      return http.Response.bytes(
        utf8.encode(jsonEncode({
          'reviews': [
            _record(
              signature: 'GONE',
              sub: 'urn:maresi:ORIGINAL',
              rating: 40,
              iat: 300,
              action: 'delete',
            ),
          ],
        })),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final deletions =
        await MangroveReviewSource(client: client).deletionsByKey('kid');

    expect(deletions.keys, ['ORIGINAL']);
    expect(deletions['ORIGINAL']?.millisecondsSinceEpoch, 300000);
  });
}
