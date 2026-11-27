import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_maps_core/open_maps_core.dart';
import 'package:open_maps/src/language.dart';
import 'package:open_maps/src/wiki/wikipedia_source.dart';

/// Prüft, dass Artikel zum Ortsnamen zuerst kommen, Nachbarn nicht mehr
/// ausgefiltert werden und der Umkreis wächst, wenn zu wenig da ist.
void main() {
  Map<String, dynamic> page({
    required int id,
    required String title,
    required double lat,
    required double lon,
  }) {
    return {
      'pageid': id,
      'title': title,
      'extract': 'Einleitung zu $title.',
      'coordinates': [
        {'lat': lat, 'lon': lon},
      ],
    };
  }

  MockClient client(List<Map<String, dynamic>> pages) {
    return MockClient((request) async {
      return http.Response(
        jsonEncode({
          'query': {
            'pages': {for (final p in pages) '${p['pageid']}': p},
          },
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
  }

  test('fremder Artikel im Umkreis kommt trotzdem durch', () async {
    final source = WikipediaSource(
      client: client([
        page(id: 1, title: 'Altenburgisches Palais', lat: 52.3758, lon: 9.7321),
      ]),
    );

    final articles = await source.near(
      const GeoPoint(52.3759, 9.7320),
      name: "Bull's Kitchen",
    );

    expect(articles.single.title, 'Altenburgisches Palais');
  });

  test('passender Artikel steht vor dem Nachbarn', () async {
    final source = WikipediaSource(
      client: client([
        page(id: 1, title: 'Altenburgisches Palais', lat: 52.3758, lon: 9.7321),
        page(id: 2, title: 'Am Steintor (Hannover)', lat: 52.3759, lon: 9.7330),
      ]),
    );

    final articles = await source.near(
      const GeoPoint(52.3759, 9.7320),
      name: 'Steintor',
    );

    expect(articles.map((a) => a.title), [
      'Am Steintor (Hannover)',
      'Altenburgisches Palais',
    ]);
  });

  test('Namensbezug schlägt Nähe', () async {
    final source = WikipediaSource(
      client: client([
        page(id: 1, title: 'Nachbargebäude', lat: 52.375900, lon: 9.732000),
        page(id: 2, title: 'Neues Rathaus (Hannover)', lat: 52.380, lon: 9.740),
      ]),
    );

    final articles = await source.near(
      const GeoPoint(52.3759, 9.7320),
      name: 'Rathaus',
    );

    expect(articles.first.title, 'Neues Rathaus (Hannover)');
  });

  test('gemeinsames Wort reicht, auch ohne exakten Titel', () async {
    final source = WikipediaSource(
      client: client([
        page(id: 1, title: 'Neues Rathaus (Hannover)', lat: 52.37, lon: 9.73),
      ]),
    );

    final articles = await source.near(
      const GeoPoint(52.3710, 9.7300),
      name: 'Rathaus',
    );

    expect(articles.single.title, 'Neues Rathaus (Hannover)');
  });

  test('weiter suchen, wenn der enge Umkreis zu wenig hat', () async {
    final source = WikipediaSource(
      client: MockClient((request) async {
        final radius =
            int.parse(request.url.queryParameters['ggsradius'] ?? '0');
        final pages = radius <= 600
            ? [page(id: 1, title: 'Rathaus', lat: 52.37, lon: 9.73)]
            : [
                page(id: 1, title: 'Rathaus', lat: 52.37, lon: 9.73),
                page(id: 2, title: 'Altes Rathaus', lat: 52.38, lon: 9.74),
                page(id: 3, title: 'Rathausplatz', lat: 52.39, lon: 9.75),
              ];
        return http.Response(
          jsonEncode({
            'query': {
              'pages': {for (final p in pages) '${p['pageid']}': p},
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    final articles = await source.near(
      const GeoPoint(52.37, 9.73),
      name: 'Rathaus',
    );

    expect(articles, hasLength(3));
  });

  test('Artikel zum Namen kommt vor den Nachbarn', () async {
    String? searchQuery;
    final source = WikipediaSource(
      client: MockClient((request) async {
        final isSearch = request.url.queryParameters['generator'] == 'search';
        if (isSearch) {
          searchQuery = request.url.queryParameters['gsrsearch'];
        }
        final pages = isSearch
            ? <Map<String, dynamic>>[
                {
                  'pageid': 1,
                  'title': 'Becker + Flöge',
                  'extract': 'Apotheke in Hannover.',
                },
              ]
            : [
                page(
                  id: 2,
                  title: 'Garnisonschule (Hannover)',
                  lat: 52.3758,
                  lon: 9.7321,
                ),
              ];
        return http.Response(
          jsonEncode({
            'query': {
              'pages': {for (final p in pages) '${p['pageid']}': p},
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    final articles = await source.near(
      const GeoPoint(52.3759, 9.7320),
      name: 'becker + flöge',
    );

    // Der Kettenartikel hat keine Koordinaten am Standort, kommt aber über die
    // Namenssuche.
    expect(articles.first.title, 'Becker + Flöge');
    // Das `+` darf nicht als Suchoperator beim Aufruf landen.
    expect(searchQuery, 'becker flöge');
  });

  test('ohne Namenssuche bleibt es bei der Geosuche', () async {
    final source = WikipediaSource(
      client: MockClient((request) async {
        final pages = request.url.queryParameters['generator'] == 'search'
            ? <Map<String, dynamic>>[
                {
                  'pageid': 1,
                  'title': 'Becker + Flöge',
                  'extract': 'Apotheke in Hannover.',
                },
              ]
            : [
                page(
                  id: 2,
                  title: 'Garnisonschule (Hannover)',
                  lat: 52.3758,
                  lon: 9.7321,
                ),
              ];
        return http.Response(
          jsonEncode({
            'query': {
              'pages': {for (final p in pages) '${p['pageid']}': p},
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    final articles = await source.near(
      const GeoPoint(52.3759, 9.7320),
      name: 'becker + flöge',
      nameSearch: false,
    );

    expect(articles.single.title, 'Garnisonschule (Hannover)');
  });

  test('Landessprache ergänzt die englische Oberfläche',
      () async {
    Language.setFrom(const Locale('en'));
    addTearDown(() => Language.setFrom(const Locale('de')));
    String? fallbackHost;
    final source = WikipediaSource(
      client: MockClient((request) async {
        final host = request.url.host;
        final isSearch = request.url.queryParameters['generator'] == 'search';
        if (!isSearch) {
          return http.Response(
            jsonEncode({'query': {'pages': <String, dynamic>{}}}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (host == 'en.wikipedia.org') {
          return http.Response(
            jsonEncode({'query': {'pages': <String, dynamic>{}}}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        fallbackHost = host;
        return http.Response(
          jsonEncode({
            'query': {
              'pages': {
                '1': {
                  'pageid': 1,
                  'title': 'Becker + Flöge',
                  'extract': 'Augenoptikunternehmen in Hannover.',
                },
              },
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    final articles = await source.near(
      const GeoPoint(52.3759, 9.7320),
      name: 'becker + flöge',
      countryCode: 'DE',
    );

    expect(fallbackHost, 'de.wikipedia.org');
    expect(articles.first.title, 'Becker + Flöge');
    expect(
      articles.first.url,
      startsWith('https://de.wikipedia.org/wiki/'),
      reason: 'der Link gehört zur deutschen Wikipedia',
    );
  });

  test('ohne Land fällt die Suche auf Englisch zurück, nicht auf Deutsch',
      () async {
    Language.setFrom(const Locale('de'));
    addTearDown(() => Language.setFrom(const Locale('de')));
    String? fallbackHost;
    final source = WikipediaSource(
      client: MockClient((request) async {
        final host = request.url.host;
        final isSearch = request.url.queryParameters['generator'] == 'search';
        if (!isSearch) {
          return http.Response(
            jsonEncode({'query': {'pages': <String, dynamic>{}}}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (host == 'de.wikipedia.org') {
          return http.Response(
            jsonEncode({'query': {'pages': <String, dynamic>{}}}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        fallbackHost = host;
        return http.Response(
          jsonEncode({
            'query': {
              'pages': {
                '1': {
                  'pageid': 1,
                  'title': 'Becker + Flöge',
                  'extract': 'Optician in Hanover.',
                },
              },
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    final articles = await source.near(
      const GeoPoint(52.3759, 9.7320),
      name: 'becker + flöge',
    );

    expect(fallbackHost, 'en.wikipedia.org');
    expect(articles.first.url, startsWith('https://en.wikipedia.org/wiki/'));
  });

  test('derselbe Artikel erscheint nur einmal, bevorzugt Nutzersprache',
      () async {
    Language.setFrom(const Locale('en'));
    addTearDown(() => Language.setFrom(const Locale('de')));
    final source = WikipediaSource(
      client: MockClient((request) async {
        final host = request.url.host;
        final isSearch = request.url.queryParameters['generator'] == 'search';
        if (!isSearch) {
          return http.Response(
            jsonEncode({'query': {'pages': <String, dynamic>{}}}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (host == 'de.wikipedia.org' || host == 'en.wikipedia.org') {
          return http.Response(
            jsonEncode({
              'query': {
                'pages': {
                  '1': {
                    'pageid': 1,
                    'title': 'Becker + Flöge',
                    'extract': 'Augenoptikunternehmen in Hannover.',
                    'pageprops': {'wikibase_item': 'Q123'},
                  },
                },
              },
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{}', 200);
      }),
    );

    final articles = await source.near(
      const GeoPoint(52.3759, 9.7320),
      name: 'becker + flöge',
      countryCode: 'DE',
    );

    expect(articles, hasLength(1));
    expect(
      articles.single.url,
      startsWith('https://en.wikipedia.org/wiki/'),
      reason: 'die Nutzersprache gewinnt bei gleichem Wikidata-Subjekt',
    );
  });

  test('aus der Landessprache zählt nur exakter Name oder Adresse',
      () async {
    Language.setFrom(const Locale('en'));
    addTearDown(() => Language.setFrom(const Locale('de')));
    final source = WikipediaSource(
      client: MockClient((request) async {
        final host = request.url.host;
        final isSearch = request.url.queryParameters['generator'] == 'search';
        if (!isSearch) {
          return http.Response(
            jsonEncode({'query': {'pages': <String, dynamic>{}}}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (host == 'en.wikipedia.org') {
          return http.Response(
            jsonEncode({'query': {'pages': <String, dynamic>{}}}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        // Nur ein Nachbar in der Landessprache, nicht der gesuchte Name.
        return http.Response(
          jsonEncode({
            'query': {
              'pages': {
                '2': page(
                  id: 2,
                  title: 'Reitwallstraße',
                  lat: 52.40,
                  lon: 9.80,
                ),
              },
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    final articles = await source.near(
      const GeoPoint(52.3759, 9.7320),
      name: 'becker + flöge',
      countryCode: 'DE',
    );

    expect(articles, isEmpty);
  });

  test('ein Artikel an derselben Adresse zählt auch in der Landessprache',
      () async {
    Language.setFrom(const Locale('en'));
    addTearDown(() => Language.setFrom(const Locale('de')));
    final source = WikipediaSource(
      client: MockClient((request) async {
        final host = request.url.host;
        final isSearch = request.url.queryParameters['generator'] == 'search';
        if (!isSearch) {
          return http.Response(
            jsonEncode({'query': {'pages': <String, dynamic>{}}}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (host == 'en.wikipedia.org') {
          return http.Response(
            jsonEncode({'query': {'pages': <String, dynamic>{}}}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response(
          jsonEncode({
            'query': {
              'pages': {
                '2': page(
                  id: 2,
                  title: 'Optikgeschäft am Steintor',
                  lat: 52.37595,
                  lon: 9.73205,
                ),
              },
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    final articles = await source.near(
      const GeoPoint(52.3759, 9.7320),
      name: 'becker + flöge',
      countryCode: 'DE',
    );

    expect(articles.single.title, 'Optikgeschäft am Steintor');
    expect(articles.single.url, startsWith('https://de.wikipedia.org/wiki/'));
  });

  test('ein gescheiterter Abruf setzt sich nicht als leer fest', () async {
    var searchCalls = 0;
    final source = WikipediaSource(
      client: MockClient((request) async {
        final isSearch = request.url.queryParameters['generator'] == 'search';
        if (!isSearch) {
          return http.Response(
            jsonEncode({
              'query': {
                'pages': {
                  '2': page(
                    id: 2,
                    title: 'Garnisonschule (Hannover)',
                    lat: 52.3758,
                    lon: 9.7321,
                  ),
                },
              },
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        searchCalls++;
        if (searchCalls == 1) {
          // Etwa 429 der Wikimedia-API oder ein kurzer Netzfehler.
          return http.Response('zu viele Anfragen', 429);
        }
        return http.Response(
          jsonEncode({
            'query': {
              'pages': {
                '1': {
                  'pageid': 1,
                  'title': 'Becker + Flöge',
                  'extract': 'Augenoptikunternehmen in Hannover.',
                },
              },
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    final failed = await source.near(
      const GeoPoint(52.3759, 9.7320),
      name: 'Becker + Flöge',
    );
    expect(failed.map((a) => a.title), isNot(contains('Becker + Flöge')));

    final retried = await source.near(
      const GeoPoint(52.3759, 9.7320),
      name: 'Becker + Flöge',
    );
    expect(retried.first.title, 'Becker + Flöge');
  });
}
