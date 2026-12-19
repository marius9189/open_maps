import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_maps_core/open_maps_core.dart';
import 'package:open_maps/src/config/services.dart';
import 'package:open_maps/src/language.dart';
import 'package:open_maps/src/search/photon_category_search.dart';

/// Prüft die weltweite Kategoriensuche über Photons `include`-Filter: kein
/// Suchtext, Radius um den Mittelpunkt, Box-Filter und Nähe-Sortierung.
void main() {
  const origin = GeoPoint(52.3759, 9.7320);

  Map<String, dynamic> feature({
    required String? name,
    required double lat,
    required double lon,
    int id = 1,
    String? street,
    String? city,
  }) {
    return {
      'type': 'Feature',
      'geometry': {
        'type': 'Point',
        'coordinates': [lon, lat],
      },
      'properties': {
        'name': ?name,
        'osm_type': 'N',
        'osm_id': id,
        'osm_key': 'amenity',
        'osm_value': 'pharmacy',
        'street': ?street,
        'city': ?city,
      },
    };
  }

  http.Response ok(List<Map<String, dynamic>> features) => http.Response(
        jsonEncode({'features': features}),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

  setUp(() => Language.code = 'de');

  test('fragt Photon mit include und Radius, sortiert nach Nähe', () async {
    late Uri request;
    final client = MockClient((req) async {
      request = req.url;
      return ok([
        feature(name: 'Restaurant weit', lat: 52.40, lon: 9.76, id: 2),
        feature(name: 'Restaurant nah', lat: 52.376, lon: 9.733, id: 1),
        feature(name: '   ', lat: 52.377, lon: 9.734, id: 3),
        feature(name: null, lat: 52.378, lon: 9.735, id: 4),
      ]);
    });

    final results = await PhotonCategorySearch(
      client: client,
      services: Services(photonBase: 'https://photon.test'),
    ).searchCategory('restaurant', near: origin, limit: 5);

    expect(request.path, '/reverse');
    expect(request.queryParameters.containsKey('q'), isFalse);
    expect(
      request.queryParameters['include'],
      'osm.amenity.restaurant,osm.amenity.food_court',
    );
    expect(request.queryParameters['radius'], '6.0');
    expect(request.queryParameters['limit'], '5');
    expect(request.queryParameters['lat'], '52.37590');
    expect(request.queryParameters['lon'], '9.73200');
    expect(request.queryParameters['lang'], 'de');

    expect(results.map((r) => r.label), ['Restaurant nah', 'Restaurant weit']);
    expect(results.first.categoryId, 'restaurant');
    expect(results.first.sourceRef, 'osm:node/1');
    expect(results.first.distanceMeters, lessThan(200));
  });

  test('mehrere Tags einer Kategorie gehen als ODER in include', () async {
    late Uri request;
    final client = MockClient((req) async {
      request = req.url;
      return ok([feature(name: 'Laden', lat: 52.376, lon: 9.733)]);
    });

    await PhotonCategorySearch(
      client: client,
      services: Services(photonBase: 'https://photon.test'),
    ).searchCategory('clothes', near: origin, limit: 80);

    expect(
      request.queryParameters['include'],
      'osm.shop.clothes,osm.shop.fashion',
    );
    // Photon liefert höchstens 50 Treffer.
    expect(request.queryParameters['limit'], '50');
  });

  test('im Kartenausschnitt fragt Photon mit bbox statt riesigem Radius',
      () async {
    late Uri request;
    const within = GeoBounds(52.37, 9.72, 52.38, 9.74);
    final client = MockClient((req) async {
      request = req.url;
      return ok([
        feature(name: 'Außerhalb', lat: 52.40, lon: 9.80, id: 2),
        feature(name: 'Innerhalb', lat: 52.376, lon: 9.733, id: 1),
      ]);
    });

    final results = await PhotonCategorySearch(
      client: client,
      services: Services(photonBase: 'https://photon.test'),
    ).searchCategory('pharmacy', near: origin, within: within, limit: 10);

    expect(request.path, '/api/');
    expect(request.queryParameters['bbox'], '9.72,52.37,9.74,52.38');
    expect(request.queryParameters.containsKey('q'), isFalse);
    expect(request.queryParameters.containsKey('radius'), isFalse);
    expect(
      request.queryParameters['include'],
      'osm.amenity.pharmacy,osm.shop.chemist',
    );
    expect(results.map((r) => r.label), ['Innerhalb']);
  });

  test('ohne OSM-Tags wird niemand gefragt', () async {
    var calls = 0;
    final client = MockClient((_) async {
      calls++;
      return ok(const []);
    });

    final results = await PhotonCategorySearch(
      client: client,
      services: Services(photonBase: 'https://photon.test'),
    ).searchCategory('other', near: origin);

    expect(results, isEmpty);
    expect(calls, 0);
  });

  test('Fehler des Servers wird weitergereicht', () async {
    final client = MockClient((_) async => http.Response('kaputt', 503));

    await expectLater(
      PhotonCategorySearch(
        client: client,
        services: Services(photonBase: 'https://photon.test'),
      ).searchCategory('pharmacy', near: origin),
      throwsException,
    );
  });
}
