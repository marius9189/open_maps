import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_maps_core/open_maps_core.dart';
import 'package:open_maps/src/search/photon_search.dart';

/// Prüft, dass ein Ortsname im Suchtext zuerst aufgelöst und der Rest in
/// seinem Umkreis gesucht wird – ohne Netz, mit festen Antworten.
void main() {
  Map<String, dynamic> feature({
    required String name,
    required String type,
    required double lat,
    required double lon,
    String? city,
    String? street,
    String? housenumber,
    String? postcode,
    String? osmKey,
    String? osmValue,
  }) {
    return {
      'type': 'Feature',
      'geometry': {
        'type': 'Point',
        'coordinates': [lon, lat],
      },
      'properties': {
        'name': name,
        'type': type,
        'osm_type': 'N',
        'osm_id': 1,
        'osm_key': osmKey ?? (type == 'district' ? 'place' : 'amenity'),
        'osm_value': osmValue ?? (type == 'district' ? 'suburb' : 'pharmacy'),
        if (city != null) 'city': city,
        if (street != null) 'street': street,
        if (housenumber != null) 'housenumber': housenumber,
        if (postcode != null) 'postcode': postcode,
      },
    };
  }

  test('Apotheke Linden sucht im Umkreis von Linden', () async {
    final requests = <Uri>[];
    final client = MockClient((request) async {
      requests.add(request.url);
      final params = request.url.queryParameters;
      final q = params['q'] ?? '';
      final scoped = params.containsKey('bbox');
      final placeOnly = request.url.query.contains('layer=');

      if (placeOnly && q == 'linden') {
        return http.Response(
          jsonEncode({
            'features': [
              feature(
                name: 'Linden-Limmer',
                type: 'district',
                lat: 52.371,
                lon: 9.699,
                city: 'Hannover',
              ),
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (scoped && q == 'apotheke') {
        return http.Response(
          jsonEncode({
            'features': [
              feature(
                name: 'Humboldt-Apotheke',
                type: 'house',
                lat: 52.372,
                lon: 9.7,
                street: 'Limmarstraße',
              ),
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('{"features":[]}', 200);
    });

    final provider = PhotonSearch(client: client);
    final outcome = await provider.search(
      'Apotheke Linden',
      near: const GeoPoint(52.3759, 9.7320),
    );

    expect(outcome.scopeLabel, 'Linden-Limmer');
    expect(outcome.results.single.label, 'Humboldt-Apotheke');
    expect(outcome.results.single.distanceMeters, lessThan(4000));

    // Erste Abfrage löst den Ort auf, danach sucht Photon die Synonyme darin.
    expect(requests.first.queryParameters['q'], 'linden');
    final scoped = requests.skip(1).toList();
    expect(
      scoped.map((request) => request.queryParameters['q']),
      containsAll(['apotheke', 'pharmacy']),
    );
    expect(
      scoped.every((request) => request.queryParameters.containsKey('bbox')),
      isTrue,
    );
  });

  test('Sonderzeichen ändern die Anfrage nicht', () async {
    final queries = <String>[];
    final client = MockClient((request) async {
      if (request.url.query.contains('layer=')) {
        return http.Response('{"features":[]}', 200);
      }
      queries.add(request.url.queryParameters['q'] ?? '');
      return http.Response(
        jsonEncode({
          'features': [
            feature(
              name: "Bull's Kitchen",
              type: 'house',
              lat: 52.37,
              lon: 9.73,
            ),
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final provider = PhotonSearch(client: client);
    final apostrophe = await provider.search("Bull's");
    final plain = await provider.search('bulls');

    expect(queries, ['bulls', 'bulls']);
    expect(apostrophe.results.single.label, plain.results.single.label);
  });

  test('exakt passender Name steht oben, auch wenn weiter weg', () async {
    final client = MockClient((request) async {
      if (request.url.query.contains('layer=')) {
        return http.Response('{"features":[]}', 200);
      }
      return http.Response(
        jsonEncode({
          'features': [
            feature(
              name: 'Burgdorfer Damm',
              type: 'house',
              lat: 52.36,
              lon: 9.78,
            ),
            feature(
              name: 'Burgdorfer Straße',
              type: 'house',
              lat: 52.37,
              lon: 9.79,
            ),
            feature(
              name: 'Burgdorf (Han)',
              type: 'house',
              lat: 52.44,
              lon: 9.95,
            ),
            feature(name: 'Burgdorf', type: 'city', lat: 52.445, lon: 9.95),
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final outcome = await PhotonSearch(client: client)
        .search('burgdorf', near: const GeoPoint(52.3759, 9.7320));

    expect(outcome.results.map((r) => r.label).toList(), [
      'Burgdorf',
      'Burgdorfer Damm',
      'Burgdorfer Straße',
      'Burgdorf (Han)',
    ]);
  });

  test(
    'Ortsauflösung nimmt den nahen Treffer, nicht den exakten fernen',
    () async {
      final client = MockClient((request) async {
        if (request.url.query.contains('layer=')) {
          return http.Response(
            jsonEncode({
              'features': [
                // Gleichnamige Stadt 200 km entfernt – exakter Name, weit weg.
                feature(name: 'Linden', type: 'city', lat: 54.25, lon: 9.18),
                // Der gesuchte Stadtteil.
                feature(
                  name: 'Linden-Limmer',
                  type: 'district',
                  lat: 52.371,
                  lon: 9.699,
                  city: 'Hannover',
                ),
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response(
          jsonEncode({
            'features': [
              feature(
                name: 'Markt-Apotheke',
                type: 'house',
                lat: 52.372,
                lon: 9.7,
              ),
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final outcome = await PhotonSearch(client: client)
          .search('Apotheke Linden', near: const GeoPoint(52.3759, 9.7320));

      expect(outcome.scopeLabel, 'Linden-Limmer');
    },
  );

  test('Ortsname steht vor gleichnamigen Straßen', () async {
    final client = MockClient((request) async {
      return http.Response(
        jsonEncode({
          'features': [
            // Nah, aber nur eine Straße.
            feature(
              name: 'Frankfurter Allee',
              type: 'street',
              lat: 52.345,
              lon: 9.719,
            ),
            feature(
              name: 'Frankfurter Straße',
              type: 'street',
              lat: 52.438,
              lon: 9.759,
            ),
            // Weit weg, aber die gesuchte Stadt.
            feature(
              name: 'Frankfurt am Main',
              type: 'city',
              lat: 50.110,
              lon: 8.682,
            ),
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final outcome = await PhotonSearch(client: client)
        .search('frankfurt', near: const GeoPoint(52.3759, 9.7320));

    expect(outcome.results.first.label, 'Frankfurt am Main');
    expect(outcome.results.first.kind, 'city');
  });

  test('Stadt gewinnt auch weit weg gegen lokale Läden', () async {
    final client = MockClient((request) async {
      return http.Response(
        jsonEncode({
          'features': [
            feature(
              name: 'Bremer Straße',
              type: 'street',
              lat: 52.376,
              lon: 9.733,
            ),
            feature(name: 'Bremen', type: 'city', lat: 53.0758, lon: 8.8072),
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final outcome = await PhotonSearch(client: client)
        .search('bremen', near: const GeoPoint(52.3759, 9.7320));

    expect(outcome.results.first.label, 'Bremen');
    expect(outcome.results.first.kind, 'city');
  });

  test('Stadt schlägt gleichnamigen Bahnhof am selben Ort', () async {
    final client = MockClient((request) async {
      return http.Response(
        jsonEncode({
          'features': [
            // Der Bahnhof liegt minimal näher am Kartenmittelpunkt.
            feature(
              name: 'Göttingen',
              type: 'house',
              lat: 51.5368,
              lon: 9.9259,
            ),
            feature(name: 'Göttingen', type: 'city', lat: 51.5328, lon: 9.9352),
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final outcome = await PhotonSearch(client: client)
        .search('göttingen', near: const GeoPoint(52.3759, 9.7320));

    expect(outcome.results.first.kind, 'city');
  });

  test('Stadt steht bei gleichem Namen vor dem Dorf', () async {
    final client = MockClient((request) async {
      return http.Response(
        jsonEncode({
          'features': [
            // Dorf direkt vor der Haustür …
            feature(
              name: 'Burgdorf',
              type: 'city',
              lat: 52.376,
              lon: 9.733,
              osmKey: 'place',
              osmValue: 'village',
            ),
            // … die Stadt weiter weg.
            feature(
              name: 'Burgdorf',
              type: 'city',
              lat: 52.445,
              lon: 9.95,
              osmKey: 'place',
              osmValue: 'city',
            ),
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final outcome = await PhotonSearch(client: client)
        .search('burgdorf', near: const GeoPoint(52.3759, 9.7320));

    expect(outcome.results.first.kind, 'city');
  });

  test('im Kartenbereich wird die Box als harte Grenze gesetzt', () async {
    late Uri last;
    final client = MockClient((request) async {
      last = request.url;
      return http.Response(
        jsonEncode({
          'features': [
            feature(name: 'Apotheke', type: 'house', lat: 52.37, lon: 9.73),
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    const box = GeoBounds(52.36, 9.72, 52.38, 9.75);
    final outcome = await PhotonSearch(client: client)
        .search('Apotheke', near: const GeoPoint(52.37, 9.73), within: box);

    // Die Oberfläche beschriftet den Kartenausschnitt selbst; der Adapter
    // liefert nur die Treffer.
    expect(outcome.scopeLabel, isNull);
    expect(last.queryParameters['bbox'], '9.72,52.36,9.75,52.38');
    // Keine Ortsnamen-Auflösung, wenn die Box schon begrenzt.
    expect(last.queryParameters.containsKey('layer'), isFalse);
  });

  test(
    'exakter Name 30 km entfernt verdrängt die nächsten Treffer nicht',
    () async {
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'features': [
              // Exakt, aber 30 km weg.
              feature(name: 'Apotheke', type: 'house', lat: 52.65, lon: 9.9),
              // Nächstgelegen, anderer Name.
              feature(
                name: 'Apotheke zur Kugel',
                type: 'house',
                lat: 52.376,
                lon: 9.733,
              ),
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final outcome = await PhotonSearch(client: client)
          .search('Apotheke', near: const GeoPoint(52.3759, 9.7320));

      expect(outcome.results.first.label, 'Apotheke zur Kugel');
    },
  );

  test('Teilname in der Nähe schlägt Namensgleiche weit weg', () async {
    late Uri last;
    final client = MockClient((request) async {
      last = request.url;
      return http.Response(
        jsonEncode({
          'features': [
            // Exakter Name, aber am anderen Ende der Republik.
            feature(
              name: 'Hochschulsport',
              type: 'house',
              lat: 53.2276,
              lon: 10.3987,
            ),
            // Teilname, zwei Kilometer weg.
            feature(
              name: 'Zentrum für Hochschulsport',
              type: 'house',
              lat: 52.3798,
              lon: 9.7133,
            ),
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final outcome = await PhotonSearch(client: client)
        .search('hochschulsport', near: const GeoPoint(52.3759, 9.7320));

    expect(outcome.results.first.label, 'Zentrum für Hochschulsport');
    // Größerer Vorrat, damit der Teilname überhaupt in die Antwort kommt.
    expect(int.parse(last.queryParameters['limit']!), greaterThan(10));
  });

  test('gleicher Wortstamm zählt als Teilname', () async {
    final client = MockClient((request) async {
      return http.Response(
        jsonEncode({
          'features': [
            // Näher, aber ohne Bezug zum Suchwort.
            feature(
              name: 'Fitnessstudio Nord',
              type: 'house',
              lat: 52.376,
              lon: 9.733,
            ),
            // Gemeinsamer Stamm „hochschul", kein Präfix des ganzen Namens.
            feature(
              name: 'Zentrum für Hochschulsport',
              type: 'house',
              lat: 52.3798,
              lon: 9.78,
            ),
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final outcome = await PhotonSearch(client: client)
        .search('hochschule', near: const GeoPoint(52.3759, 9.7320));

    expect(outcome.results.first.label, 'Zentrum für Hochschulsport');
  });

  test('Synonyme werden in eigenen Anfragen mitgesucht', () async {
    final queries = <String>[];
    final client = MockClient((request) async {
      final q = request.url.queryParameters['q']!;
      queries.add(q);
      final features = switch (q) {
        'hochschulsport' => [
          feature(
            name: 'Zentrum für Hochschulsport',
            type: 'house',
            lat: 52.3798,
            lon: 9.7133,
          ),
        ],
        'unisport' => [
          feature(
            name: 'Parkplatz Unisport',
            type: 'house',
            lat: 52.3790,
            lon: 9.7140,
          ),
        ],
        _ => <Map<String, dynamic>>[],
      };
      return http.Response(
        jsonEncode({'features': features}),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final outcome = await PhotonSearch(client: client)
        .search('unisport', near: const GeoPoint(52.3759, 9.7320));

    expect(queries, containsAll(['unisport', 'hochschulsport']));
    expect(
      outcome.results.map((r) => r.label),
      containsAll(['Zentrum für Hochschulsport', 'Parkplatz Unisport']),
    );
  });

  test(
    'Adresse geht an die strukturierte Suche und kommt eindeutig zurück',
    () async {
      final requests = <Uri>[];
      final client = MockClient((request) async {
        requests.add(request.url);
        if (request.url.path == '/structured') {
          return http.Response(
            jsonEncode({
              'features': [
                // Das Haus selbst.
                feature(
                  name: '',
                  type: 'house',
                  lat: 52.373824,
                  lon: 9.7315587,
                  street: 'Am Marstall',
                  housenumber: '19',
                  postcode: '30159',
                  city: 'Hannover',
                  osmKey: 'building',
                  osmValue: 'apartments',
                ),
                // Ein Laden im selben Haus – gleiche Adresse, gleicher Ort.
                feature(
                  name: 'Praxis am Marstall',
                  type: 'house',
                  lat: 52.373824,
                  lon: 9.7315587,
                  street: 'Am Marstall',
                  housenumber: '19',
                  postcode: '30159',
                  city: 'Hannover',
                ),
                // Die Nachbarhausnummer darf die gefragte nicht verdrängen.
                feature(
                  name: '',
                  type: 'house',
                  lat: 52.3739,
                  lon: 9.7317,
                  street: 'Am Marstall',
                  housenumber: '21',
                  postcode: '30159',
                  city: 'Hannover',
                  osmKey: 'building',
                  osmValue: 'yes',
                ),
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{"features":[]}', 200);
      });

      final outcome = await PhotonSearch(client: client).search(
        'Am Marstall 19, 30159 Hannover',
        near: const GeoPoint(52.3759, 9.7320),
      );

      expect(requests.single.path, '/structured');
      expect(
        requests.single.queryParameters,
        containsPair('street', 'Am Marstall'),
      );
      expect(
        requests.single.queryParameters,
        containsPair('housenumber', '19'),
      );
      expect(
        requests.single.queryParameters,
        containsPair('postcode', '30159'),
      );
      expect(requests.single.queryParameters, containsPair('city', 'Hannover'));
      // Keine Ortsauflösung über Photon-Ebenen.
      expect(requests.single.queryParameters.containsKey('layer'), isFalse);

      expect(outcome.results.map((result) => result.label), ['Am Marstall 19']);
      expect(outcome.results.single.subtitle, '30159 Hannover');
      expect(outcome.results.single.isAddress, isTrue);
      expect(outcome.isAddress, isTrue);
    },
  );

  test(
    'Adresse ohne strukturierten Treffer fällt auf Freitext zurück',
    () async {
      final requests = <Uri>[];
      final client = MockClient((request) async {
        requests.add(request.url);
        if (request.url.path == '/structured') {
          return http.Response('{"features":[]}', 200);
        }
        return http.Response(
          jsonEncode({
            'features': [
              feature(
                name: '',
                type: 'house',
                lat: 52.373824,
                lon: 9.7315587,
                street: 'Am Marstall',
                housenumber: '19',
                postcode: '30159',
                city: 'Hannover',
                osmKey: 'building',
                osmValue: 'apartments',
              ),
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final outcome = await PhotonSearch(client: client).search(
        'Am Marstall 19, 30159 Hannover',
        near: const GeoPoint(52.3759, 9.7320),
      );

      // Erst strukturiert, dann die ganze Adresse als Freitext – aber ohne
      // Ortsnamen-Auflösung, die sonst bei „19 30159 hannover“ anspringt.
      expect(requests.map((uri) => uri.path), ['/structured', '/api/']);
      expect(
        requests.last.queryParameters['q'],
        'am marstall 19 30159 hannover',
      );
      expect(requests.last.queryParameters.containsKey('layer'), isFalse);
      expect(outcome.results.single.label, 'Am Marstall 19');
      expect(outcome.isAddress, isTrue);
    },
  );

  test('ohne Ortsnamen bleibt die Suche unverändert', () async {
    final client = MockClient((request) async {
      if (request.url.query.contains('layer=')) {
        return http.Response('{"features":[]}', 200);
      }
      return http.Response(
        jsonEncode({
          'features': [
            feature(name: 'Café Meier', type: 'house', lat: 52.37, lon: 9.73),
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final outcome = await PhotonSearch(client: client).search('Café');
    expect(outcome.scopeLabel, isNull);
    expect(outcome.isAddress, isFalse);
    expect(outcome.results.single.label, 'Café Meier');
  });
}
