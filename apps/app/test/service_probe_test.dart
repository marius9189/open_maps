import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_maps/src/config/service_overrides.dart';
import 'package:open_maps/src/config/service_probe.dart';
import 'package:open_maps/src/config/services.dart';
import 'package:open_maps/src/osm/osm_endpoints.dart';

void main() {
  ServiceProbe probe(MockClient client) => ServiceProbe(client: client);

  test('Photon wird über /api/ geprüft', () async {
    late Uri seen;
    final result = await probe(MockClient((request) async {
      seen = request.url;
      return http.Response(
        jsonEncode({'features': []}),
        200,
        headers: {'content-type': 'application/json'},
      );
    })).check(
      ServiceSource.photon,
      Services(photonBase: 'https://photon.example'),
    );

    expect(result.ok, isTrue);
    expect(seen.path, '/api/');
    expect(seen.host, 'photon.example');
  });

  test('ein Statuscode wird gemeldet, nicht übernommen', () async {
    final result = await probe(
      MockClient((_) async => http.Response('busy', 503)),
    ).check(
      ServiceSource.nominatim,
      Services(nominatimBase: 'https://nominatim.example'),
    );

    expect(result.ok, isFalse);
    expect(result.issue, ServiceProbeIssue.status);
    expect(result.statusCode, 503);
    expect(result.endpoint, contains('nominatim.example'));
  });

  test('ein Netzfehler gilt als nicht erreichbar', () async {
    final result = await probe(
      MockClient((_) async => throw http.ClientException('blocked')),
    ).check(
      ServiceSource.wikipedia,
      Services(wikipediaHostPattern: 'wiki.example'),
    );

    expect(result.issue, ServiceProbeIssue.unreachable);
  });

  test('Wikipedia braucht eine query-Antwort', () async {
    final result = await probe(
      MockClient((_) async => http.Response(
            jsonEncode({'batchcomplete': true}),
            200,
          )),
    ).check(
      ServiceSource.wikipedia,
      Services(wikipediaHostPattern: 'wiki.example'),
    );

    expect(result.issue, ServiceProbeIssue.content);
    expect(result.expected, ServiceExpectation.wikipedia);
  });

  test('Kartenstil: Version, Quellen und Quellenangabe', () async {
    Future<ServiceProbeResult> check(
      Map<String, Object?> style, {
      String fallbackAttribution = '',
    }) =>
        probe(MockClient((_) async => http.Response(jsonEncode(style), 200)))
            .checkMapStyle(
          'https://tiles.example/style.json',
          fallbackAttribution: fallbackAttribution,
        );

    final ok = await check({
      'version': 8,
      'sources': {
        'osm': {
          'type': 'vector',
          'attribution': '© OpenStreetMap-Mitwirkende',
        },
      },
    });
    expect(ok.ok, isTrue);
    expect(ok.warning, isNull);

    final noAttribution = await check({
      'version': 8,
      'sources': {
        'osm': {'type': 'vector'},
      },
    });
    expect(noAttribution.issue, ServiceProbeIssue.attribution);

    // Die OpenFreeMap-Stile tragen keine Angabe im JSON; unsere Presets
    // bringen sie aus dem Profil mit.
    final fromProfile = await check(
      {
        'version': 8,
        'sources': {
          'osm': {'type': 'vector'},
        },
      },
      fallbackAttribution: 'OpenFreeMap © OpenMapTiles',
    );
    expect(fromProfile.ok, isTrue);

    final wrongVersion = await check({
      'version': 7,
      'sources': {
        'osm': {'attribution': 'x'},
      },
    });
    expect(wrongVersion.issue, ServiceProbeIssue.content);
  });

  test('Kartenstil: http-Teile geben einen Hinweis', () async {
    final result = await probe(
      MockClient((_) async => http.Response(
            jsonEncode({
              'version': 8,
              'sources': {
                'osm': {'attribution': 'x'},
              },
              'sprite': 'http://tiles.example/sprite',
            }),
            200,
          )),
    ).checkMapStyle('https://tiles.example/style.json');

    expect(result.ok, isTrue);
    expect(result.warning, ServiceProbeWarning.insecureAssets);
  });

  test('OSM-Capabilities werden als JSON erkannt', () async {
    final paths = <String>[];
    final result = await probe(MockClient((request) async {
      paths.add(request.url.host);
      if (request.url.path.endsWith('/capabilities')) {
        return http.Response(
          jsonEncode({
            'version': '0.6',
            'generator': 'OpenStreetMap server',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('<html></html>', 200);
    })).check(
      ServiceSource.osm,
      Services(
        osm: OsmEndpoints.production,
        osmHistoryBase: 'https://api.openstreetmap.org',
      ),
    );

    expect(result.ok, isTrue);
    expect(paths.first, 'api.openstreetmap.org');
  });

  test('Mangrove prüft API, Upload und Dateien', () async {
    final paths = <String>[];
    final result = await probe(MockClient((request) async {
      paths.add('${request.method} ${request.url.host}${request.url.path}');
      if (request.url.path == '/reviews') {
        return http.Response(jsonEncode({'reviews': []}), 200);
      }
      return http.Response('', 405);
    })).check(
      ServiceSource.mangrove,
      Services(
        mangroveBase: 'https://api.mangrove.example',
        mangroveUploadBase: 'https://upload.mangrove.example',
        mangroveFilesBase: 'https://files.mangrove.example',
      ),
    );

    expect(result.ok, isTrue);
    // Der Dateidienst bleibt ungeprüft: er wird nur als Bildadresse benutzt
    // und braucht kein CORS.
    expect(paths, [
      'GET api.mangrove.example/reviews',
      'OPTIONS upload.mangrove.example/',
    ]);
  });
}
