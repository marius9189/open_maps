import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_maps_core/open_maps_core.dart';
import 'package:open_maps/src/search/poi_archive.dart';

/// Prüft die vorberechneten Kategorie-Kacheln: Region wählen, nur die
/// passenden Kacheln laden, nach Nähe sortieren, außerhalb der Abdeckung den
/// Rückfall nehmen.
void main() {
  const base = 'https://karte.test/pois/';

  final index = jsonEncode({
    'regions': [
      {
        'id': 'ni',
        'label': 'Niedersachsen',
        'path': 'ni/',
        'bbox': [9.4, 52.3, 10.1, 52.6],
        'tileSize': 0.5,
      },
    ],
  });

  MockClient client(Map<String, Object> files) {
    return MockClient((request) async {
      final path = request.url.path.replaceFirst('/pois/', '');
      final body = files[path];
      if (body == null) return http.Response('not found', 404);
      return http.Response(
        jsonEncode(body),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
  }

  PoiArchive archive(MockClient httpClient) =>
      PoiArchive(client: httpClient, base: Uri.parse(base));

  test('lädt die Kategorie, sortiert nach Nähe und begrenzt', () async {
    final archiveClient = client({
      'index.json': jsonDecode(index),
      'ni/tiles/379/284/pharmacy.json': [
        ['Apotheke weit', 52.42, 9.80],
        ['Apotheke nah', 52.376, 9.733],
        ['Apotheke mittel', 52.39, 9.76],
      ],
    });

    final results = await archive(archiveClient).search(
      'pharmacy',
      near: const GeoPoint(52.3759, 9.7320),
      limit: 2,
    );

    expect(results.map((r) => r.label), ['Apotheke nah', 'Apotheke mittel']);
    expect(results.first.categoryId, 'pharmacy');
    expect(results.first.source, 'osm');
  });

  test('lässt Punkte außerhalb des 6-km-Umkreises weg', () async {
    final archiveClient = client({
      'index.json': jsonDecode(index),
      'ni/tiles/379/284/cafe.json': [
        ['Café nah', 52.376, 9.733],
        ['Café 14 km weg', 52.48, 9.62],
      ],
    });

    final results = await archive(archiveClient)
        .search('cafe', near: const GeoPoint(52.3759, 9.7320));

    expect(results.map((r) => r.label), ['Café nah']);
  });

  test('lädt im Kartenausschnitt alle berührten Kacheln und filtert die Box',
      () async {
    final requests = <String>[];
    final archiveClient = MockClient((request) async {
      requests.add(request.url.path);
      final files = <String, Object>{
        'index.json': jsonDecode(index),
        'ni/tiles/378/284/cafe.json': [
          ['Café links unten', 52.495, 9.495],
        ],
        'ni/tiles/379/285/cafe.json': [
          ['Café rechts oben', 52.505, 9.505],
          ['Café außerhalb', 52.53, 9.53],
        ],
      };
      final path = request.url.path.replaceFirst('/pois/', '');
      final body = files[path];
      if (body == null) return http.Response('not found', 404);
      return http.Response(
        jsonEncode(body),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final results = await archive(archiveClient).search(
      'cafe',
      near: const GeoPoint(52.5, 9.5),
      within: const GeoBounds(52.49, 9.49, 52.51, 9.51),
    );

    expect(
      results.map((r) => r.label),
      unorderedEquals(['Café links unten', 'Café rechts oben']),
    );
    expect(
      requests.where((path) => path.contains('/tiles/')),
      hasLength(4),
    );
  });

  test('eine Kategorie ohne Treffer fehlt als Datei und ergibt leer', () async {
    final archiveClient = client({'index.json': jsonDecode(index)});
    final results = await archive(archiveClient)
        .search('bench', near: const GeoPoint(52.3759, 9.7320));
    expect(results, isEmpty);
  });

  test('ohne passende Region fällt die Suche auf den Rückfall zurück',
      () async {
    final archiveClient = client({'index.json': jsonDecode(index)});
    final fallback = _RecordingCategorySearch();

    final results = await PoiFileCategorySearch(
      archive: archive(archiveClient),
      fallback: fallback,
    ).searchCategory('pharmacy', near: const GeoPoint(48.13, 11.57));

    expect(results.single.label, 'aus dem Rückfall');
    expect(fallback.calls, 1);
  });

  test('mit Region fragt die Suche den Rückfall gar nicht', () async {
    final archiveClient = client({
      'index.json': jsonDecode(index),
      'ni/tiles/379/284/pharmacy.json': [
        ['Apotheke nah', 52.376, 9.733],
      ],
    });
    final fallback = _RecordingCategorySearch();

    final results = await PoiFileCategorySearch(
      archive: archive(archiveClient),
      fallback: fallback,
    ).searchCategory('pharmacy', near: const GeoPoint(52.3759, 9.7320));

    expect(results.single.label, 'Apotheke nah');
    expect(fallback.calls, 0);
  });

  test('zu großer Ausschnitt überlässt die Suche dem Rückfall', () async {
    final archiveClient = client({'index.json': jsonDecode(index)});
    final fallback = _RecordingCategorySearch();

    final results = await PoiFileCategorySearch(
      archive: archive(archiveClient),
      fallback: fallback,
    ).searchCategory(
      'pharmacy',
      near: const GeoPoint(52.3759, 9.7320),
      within: const GeoBounds(47.0, 6.0, 55.0, 15.0),
    );

    expect(results.single.label, 'aus dem Rückfall');
    expect(fallback.calls, 1);
  });

  test('ein Netzfehler auf einer Kachel geht an den Rückfall', () async {
    final archiveClient = MockClient((request) async {
      final path = request.url.path.replaceFirst('/pois/', '');
      if (path == 'index.json') {
        return http.Response(
          index,
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      throw http.ClientException('Netz weg');
    });
    final fallback = _RecordingCategorySearch();

    final results = await PoiFileCategorySearch(
      archive: archive(archiveClient),
      fallback: fallback,
    ).searchCategory('pharmacy', near: const GeoPoint(52.3759, 9.7320));

    expect(results.single.label, 'aus dem Rückfall');
    expect(fallback.calls, 1);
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
        label: 'aus dem Rückfall',
        point: GeoPoint(48.13, 11.57),
        categoryId: 'pharmacy',
      ),
    ];
  }
}
