import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_maps/src/config/services.dart';
import 'package:open_maps_core/open_maps_core.dart';
import 'package:open_maps/src/search/overpass_category_search.dart';

void main() {
  test('sucht Kleidung im Umkreis und sortiert nach Nähe', () async {
    late Uri request;
    final client = MockClient((req) async {
      request = req.url;
      return http.Response(
        jsonEncode({
          'elements': [
            {
              'type': 'node',
              'id': 2,
              'lat': 52.40,
              'lon': 9.75,
              'tags': {
                'name': 'Kleidung weit',
                'addr:street': 'Weg',
                'addr:housenumber': '2',
              },
            },
            {
              'type': 'way',
              'id': 1,
              'center': {'lat': 52.376, 'lon': 9.733},
              'tags': {'name:de': 'Kleidung nah'},
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final outcome = await OverpassCategorySearch(
      client: client,
      services: Services(
        overpassEndpoints: ['https://overpass.test/api/interpreter'],
      ),
    ).searchCategory(
      'clothes',
      near: const GeoPoint(52.3759, 9.7320),
    );

    expect(request.queryParameters['data'], contains('nwr[shop=clothes]'));
    expect(request.queryParameters['data'], contains('around:6000'));
    expect(outcome.map((result) => result.label).toList(), [
      'Kleidung nah',
      'Kleidung weit',
    ]);
    expect(outcome.first.categoryId, 'clothes');
    expect(outcome.first.sourceRef, 'osm:way/1');
    expect(outcome.last.subtitle, 'Weg 2');
  });

  test('nimmt den zweiten Endpunkt, wenn der erste ausfällt', () async {
    final requests = <Uri>[];
    final client = MockClient((req) async {
      requests.add(req.url);
      if (req.url.host == 'overpass.one') {
        return http.Response('busy', 503);
      }
      return http.Response(
        jsonEncode({
          'elements': [
            {
              'type': 'node',
              'id': 3,
              'lat': 52.376,
              'lon': 9.733,
              'tags': {'name': 'Testladen'},
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final outcome = await OverpassCategorySearch(
      client: client,
      services: Services(overpassEndpoints: [
        'https://overpass.one/api/interpreter',
        'https://overpass.two/api/interpreter',
      ]),
    ).searchCategory('bakery', near: const GeoPoint(52.3759, 9.7320));

    expect(requests, hasLength(2));
    expect(outcome.single.label, 'Testladen');
  });

  test('ein Ausfall sperrt nur den kaputten Endpunkt', () async {
    final hosts = <String>[];
    final client = MockClient((req) async {
      hosts.add(req.url.host);
      if (req.url.host == 'overpass.bad') {
        return http.Response('busy', 503);
      }
      return http.Response(
        jsonEncode({
          'elements': [
            {
              'type': 'node',
              'id': 4,
              'lat': 52.376,
              'lon': 9.733,
              'tags': {'name': 'Bäckerei Test'},
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final provider = OverpassCategorySearch(
      client: client,
      services: Services(overpassEndpoints: [
        'https://overpass.bad/api/interpreter',
        'https://overpass.good/api/interpreter',
      ]),
    );

    await provider.searchCategory('bakery', near: const GeoPoint(52.3759, 9.7320));
    await provider.searchCategory('bakery', near: const GeoPoint(52.3759, 9.7320));

    // Der tote Endpunkt wird nicht erneut gefragt, der gesunde schon –
    // und zwar zuerst, weil er zuletzt geantwortet hat.
    expect(hosts, ['overpass.bad', 'overpass.good', 'overpass.good']);
  });

  test('pausiert nach einem Ausfall statt jede Suche zu wiederholen', () async {
    var calls = 0;
    final provider = OverpassCategorySearch(
      client: MockClient((_) async {
        calls++;
        return http.Response('busy', 503);
      }),
      services: Services(
        overpassEndpoints: ['https://overpass.test/api/interpreter'],
      ),
    );

    await expectLater(
      provider.searchCategory('bakery', near: const GeoPoint(52.3759, 9.7320)),
      throwsException,
    );
    await expectLater(
      provider.searchCategory('bakery', near: const GeoPoint(52.3759, 9.7320)),
      throwsException,
    );

    expect(calls, 1);
  });

  test('ohne Endpunkt wird kein Server gefragt', () async {
    var calls = 0;
    final provider = OverpassCategorySearch(
      client: MockClient((_) async {
        calls++;
        return http.Response('{}', 200);
      }),
    );

    await expectLater(
      provider.searchCategory('bakery', near: const GeoPoint(52.3759, 9.7320)),
      throwsStateError,
    );
    expect(calls, 0);
  });

  test('ohne Endpunkt übernimmt der Rückfall', () async {
    var calls = 0;
    final fallback = _RecordingCategorySearch();
    final provider = OverpassCategorySearch(
      client: MockClient((_) async {
        calls++;
        return http.Response('{}', 200);
      }),
      fallback: fallback,
    );

    final results = await provider.searchCategory(
      'bakery',
      near: const GeoPoint(52.3759, 9.7320),
    );

    expect(calls, 0);
    expect(fallback.calls, 1);
    expect(results.single.label, 'vom Rückfall');
  });
}

class _RecordingCategorySearch implements CategorySearchProvider {
  int calls = 0;

  @override
  Future<List<SearchResult>> searchCategory(
    String categoryId, {
    GeoPoint? near,
    int limit = 30,
    GeoBounds? within,
  }) async {
    calls++;
    return const [
      SearchResult(
        label: 'vom Rückfall',
        point: GeoPoint(52.376, 9.733),
        categoryId: 'bakery',
      ),
    ];
  }
}
