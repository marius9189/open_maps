import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_maps_core/open_maps_core.dart';
import 'package:open_maps/src/search/poi_archive.dart';

/// Prüft die vorberechneten Kategorie-Dateien: Region wählen, laden,
/// nach Nähe sortieren, außerhalb der Abdeckung den Rückfall nehmen.
void main() {
  const base = 'https://karte.test/pois/';

  final index = jsonEncode({
    'regions': [
      {
        'id': 'ni',
        'label': 'Niedersachsen',
        'path': 'ni/',
        'bbox': [9.6, 52.3, 9.9, 52.5],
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
      'ni/pharmacy.json': [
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
      'ni/cafe.json': [
        ['Café nah', 52.376, 9.733],
        ['Café Hannover-Mitte? nein, 15 km weg', 52.51, 9.95],
      ],
    });

    final results = await archive(archiveClient)
        .search('cafe', near: const GeoPoint(52.3759, 9.7320));

    expect(results.map((r) => r.label), ['Café nah']);
  });

  test('im Kartenausschnitt zählt die Box statt des Radius', () async {
    final archiveClient = client({
      'index.json': jsonDecode(index),
      'ni/cafe.json': [
        ['Café im Ausschnitt', 52.376, 9.733],
        ['Café knapp daneben', 52.40, 9.80],
      ],
    });

    final results = await archive(archiveClient).search(
      'cafe',
      near: const GeoPoint(52.3759, 9.7320),
      within: const GeoBounds(52.37, 9.72, 52.38, 9.74),
    );

    expect(results.map((r) => r.label), ['Café im Ausschnitt']);
  });

  test('eine Kategorie ohne Treffer fehlt als Datei und ergibt leer', () async {
    final archiveClient = client({'index.json': jsonDecode(index)});
    final results = await archive(archiveClient)
        .search('bench', near: const GeoPoint(52.3759, 9.7320));
    expect(results, isEmpty);
  });

  test('ohne passende Region fällt die Suche auf Overpass zurück', () async {
    final archiveClient = client({'index.json': jsonDecode(index)});
    final fallback = _RecordingCategorySearch();

    final results = await PoiFileCategorySearch(
      archive: archive(archiveClient),
      fallback: fallback,
    ).searchCategory('pharmacy', near: const GeoPoint(48.13, 11.57));

    expect(results.single.label, 'aus Overpass');
    expect(fallback.calls, 1);
  });

  test('mit Region fragt die Suche Overpass gar nicht', () async {
    final archiveClient = client({
      'index.json': jsonDecode(index),
      'ni/pharmacy.json': [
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
        label: 'aus Overpass',
        point: GeoPoint(48.13, 11.57),
        categoryId: 'pharmacy',
      ),
    ];
  }
}
