import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_maps_core/open_maps_core.dart';
import 'package:open_maps/src/wiki/wikipedia_source.dart';

/// Prüft, dass Artikel zum Ortsnamen zuerst kommen und Nachbarn nur
/// gekennzeichnet angehängt werden – die reine Geosuche liefert sonst das
/// Nachbargebäude.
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

  test('fremder Artikel im Umkreis zählt nur als Nachbar', () async {
    final source = WikipediaSource(
      client: client([
        page(id: 1, title: 'Altenburgisches Palais', lat: 52.3758, lon: 9.7321),
      ]),
    );

    final articles = await source.near(
      const GeoPoint(52.3759, 9.7320),
      name: "Bull's Kitchen",
    );

    expect(articles.single.nameMatch, isFalse);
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
    expect(articles.first.nameMatch, isTrue);
    expect(articles.last.nameMatch, isFalse);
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
    expect(articles.single.nameMatch, isTrue);
  });
}
