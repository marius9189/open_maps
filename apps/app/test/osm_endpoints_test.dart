import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/src/osm/osm_endpoints.dart';
import 'package:open_maps_core/open_maps_core.dart';

void main() {
  const point = GeoPoint(52.3712, 9.7321);
  const production = OsmEndpoints.production;

  group('Notiz-Links', () {
    test('nimmt eine Notiz auf dem konfigurierten Host', () {
      expect(
        production.safeNoteUri('https://www.openstreetmap.org/note/4242')?.path,
        '/note/4242',
      );
    });

    test('weist fremde Schemata und Hosts ab', () {
      expect(production.safeNoteUri('javascript:alert(1)'), isNull);
      expect(
        production.safeNoteUri('data:text/html,<script>alert(1)</script>'),
        isNull,
      );
      expect(production.safeNoteUri('https://example.org/note/1'), isNull);
      expect(
        production.safeNoteUri('https://openstreetmap.org.evil.example/note/1'),
        isNull,
      );
      expect(production.safeNoteUri('http://www.openstreetmap.org/note/1'), isNull);
    });

    test('weist Query, Fragment und andere Pfade ab', () {
      expect(
        production.safeNoteUri('https://www.openstreetmap.org/note/1?next=x'),
        isNull,
      );
      expect(
        production.safeNoteUri('https://www.openstreetmap.org/note/1#x'),
        isNull,
      );
      expect(
        production.safeNoteUri('https://www.openstreetmap.org/user/ada'),
        isNull,
      );
      expect(
        production.safeNoteUri('https://www.openstreetmap.org/note/1/../../x'),
        isNull,
      );
    });

    test('der Dev-Server hat seine eigenen Links', () {
      expect(
        OsmEndpoints.dev.safeNoteUri(
          'https://master.apis.dev.openstreetmap.org/note/7',
        ),
        isNotNull,
      );
      // Ein Link auf Produktion gehört nicht zur Dev-Umgebung.
      expect(
        OsmEndpoints.dev.safeNoteUri('https://www.openstreetmap.org/note/7'),
        isNull,
      );
      expect(
        OsmEndpoints.dev.noteUri(7).host,
        'master.apis.dev.openstreetmap.org',
      );
    });
  });

  group('Editor-Links', () {
    test('baut den Link für ein bekanntes Objekt', () {
      final uri = production.editUri(type: 'node', id: 123, point: point);

      expect(uri, isNotNull);
      expect(uri!.host, 'www.openstreetmap.org');
      expect(uri.path, '/edit');
      expect(uri.queryParameters, {'node': '123'});
      expect(uri.fragment, 'map=19/52.37120/9.73210');
    });

    test('Way und Relation gehen genauso', () {
      expect(
        production.editUri(type: 'way', id: 7, point: point)?.queryParameters,
        {'way': '7'},
      );
      expect(
        production
            .editUri(type: 'relation', id: 7, point: point)
            ?.queryParameters,
        {'relation': '7'},
      );
    });

    test('ohne brauchbare Kennung gibt es keinen Link', () {
      expect(production.editUri(type: 'node', id: null, point: point), isNull);
      expect(production.editUri(type: null, id: 1, point: point), isNull);
      expect(production.editUri(type: 'node', id: 0, point: point), isNull);
      expect(production.editUri(type: 'node', id: -1, point: point), isNull);
      expect(
        production.editUri(type: 'changeset', id: 1, point: point),
        isNull,
      );
    });

    test('der Dev-Server öffnet seinen eigenen Editor', () {
      expect(
        OsmEndpoints.dev.editUri(type: 'node', id: 1, point: point)?.host,
        'master.apis.dev.openstreetmap.org',
      );
    });
  });

  group('Weitere Adressen', () {
    test('Dev leitet alle OSM-Adressen auf einen Host', () {
      expect(OsmEndpoints.dev.notesUri().host, 'master.apis.dev.openstreetmap.org');
      expect(OsmEndpoints.dev.tokenUri().path, '/oauth2/token');
      expect(
        OsmEndpoints.dev.userDetailsUri().path,
        '/api/0.6/user/details.json',
      );
    });
  });
}
