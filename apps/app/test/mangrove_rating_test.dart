import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_maps/src/reviews/mangrove_reviews.dart';import 'package:open_maps/src/reviews/mangrove_summaries.dart';

/// Mangrove liefert Bewertungen von 0 bis 100, und der Maßstab beginnt bei
/// einem Stern: 0 Punkte sind 1★, 100 sind 5★, dazwischen 25 Stufen je Stern.
/// Genau diese Umrechnung steht hier auf der Leitung, nicht `rating / 20`.
void main() {
  http.Response reviews(List<Map<String, dynamic>> items) => http.Response(
        jsonEncode({'reviews': items}),
        200,
        headers: {'content-type': 'application/json'},
      );

  Map<String, dynamic> item(String signature, num rating) => {
        'signature': signature,
        'payload': {
          'sub': 'geo:52.37,9.73?q=Caf%C3%A9&u=25',
          'rating': rating,
          'iat': 1700000000,
        },
      };

  test('liest Mangrove-Punkte als Sterne von 1 bis 5', () async {
    final source = MangroveReviewSource(
      client: MockClient((request) async => reviews([
        item('a', 0),
        item('b', 25),
        item('c', 50),
        item('d', 75),
        item('e', 100),
      ])),
    );

    final parsed = await source.forSubject('geo:52.37,9.73?q=Caf%C3%A9&u=25');
    expect(
      parsed.map((r) => r.rating).toList(),
      <double>[1, 2, 3, 4, 5],
    );
  });

  test('behält Zwischenstufen', () async {
    final source = MangroveReviewSource(
      client: MockClient((request) async => reviews([item('a', 60)])),
    );

    final parsed = await source.forSubject('geo:52.37,9.73?q=Caf%C3%A9&u=25');
    expect(parsed.single.rating, closeTo(3.4, 0.001));
  });

  test('nimmt den Nickname als Autor, sonst die Herkunft der App', () async {
    final source = MangroveReviewSource(
      client: MockClient(
        (request) async => http.Response(
          jsonEncode({
            'reviews': [
              {
                'signature': 'a',
                'payload': {
                  'sub': 'geo:52.37,9.73?q=Caf%C3%A9&u=25',
                  'rating': 75,
                  'iat': 1700000000,
                  'metadata': {'nickname': 'Ada'},
                },
              },
              {
                'signature': 'b',
                'payload': {
                  'sub': 'geo:52.37,9.73?q=Caf%C3%A9&u=25',
                  'rating': 75,
                  'iat': 1700000000,
                  'metadata': {'client_id': 'https://karte.example'},
                },
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );

    final parsed = await source.forSubject('geo:52.37,9.73?q=Caf%C3%A9&u=25');
    expect(parsed.map((r) => r.author).toList(), [
      'Ada',
      'https://karte.example',
    ]);
  });

  test('holt die eigenen Bewertungen über den Schlüssel', () async {
    final source = MangroveReviewSource(
      client: MockClient((request) async {
        expect(request.url.path, '/reviews');
        expect(request.url.queryParameters['kid'], 'PEM-KEY');
        return reviews([item('a', 75)]);
      }),
    );

    final mine = await source.byKey('PEM-KEY');
    expect(mine.single.id, 'a');
    expect(mine.single.rating, 4, reason: '75 Punkte sind 4 Sterne');
    expect(mine.single.subject, 'geo:52.37,9.73?q=Caf%C3%A9&u=25');
  });

  test('liest Löschvermerke als Kennung und Zeitpunkt', () async {
    final source = MangroveReviewSource(
      client: MockClient((request) async {
        expect(request.url.queryParameters['action'], 'delete');
        return http.Response(
          jsonEncode({
            'reviews': [
              {
                'signature': 'vermerk',
                'payload': {
                  'sub': 'urn:maresi:die-kennung',
                  'action': 'delete',
                  'iat': 1700000000,
                },
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final deletions = await source.deletionsByKey('PEM-KEY');
    expect(deletions.keys, ['die-kennung']);
    expect(
      deletions['die-kennung'],
      DateTime.fromMillisecondsSinceEpoch(1700000000 * 1000, isUtc: true),
    );
  });

  test('rechnet die Kurzfassung genauso um', () async {
    final source = MangroveReviewSummarySource(
      client: MockClient(
        (request) async => http.Response(
          jsonEncode({'count': 2, 'rating': 75}),
          200,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );

    final summary = await source.forSubject('geo:52.37,9.73?q=Caf%C3%A9&u=25');
    expect(summary, isNotNull);
    expect(summary!.count, 2);
    expect(summary.average, closeTo(4, 0.001));
  });
}
