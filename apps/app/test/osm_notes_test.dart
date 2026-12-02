import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_maps/src/config/services.dart';
import 'package:open_maps/src/osm/osm_endpoints.dart';
import 'package:open_maps/src/reports/osm_notes.dart';
import 'package:open_maps_core/open_maps_core.dart';

PoiReport _report({int? noteId}) => PoiReport(
      id: 'r1',
      kind: PoiReportKind.hours,
      title: 'Bäckerei Meier',
      point: const GeoPoint(52.3712, 9.7321),
      osmRef: 'osm:node/123',
      newValue: 'Mo–Fr 07:00–18:00',
      noteId: noteId,
      createdAt: DateTime.utc(2026, 11, 28),
      updatedAt: DateTime.utc(2026, 11, 28),
    );

void main() {
  group('OsmNotes', () {
    test('legt eine Notiz an und liest die Kennung aus XML', () async {
      late http.Request seen;
      final client = MockClient((request) async {
        seen = request;
        return http.Response(
          '<osm><note><id>4242</id><status>open</status></note></osm>',
          200,
        );
      });

      final note = await OsmNotes(services: Services(osm: OsmEndpoints.production), client: client).send(
        _report(),
        locale: 'de',
      );

      expect(note.id, 4242);
      expect(note.url, 'https://www.openstreetmap.org/note/4242');
      expect(seen.method, 'POST');
      expect(seen.url.path, '/api/0.6/notes');
      expect(seen.body, contains('lat=52.371200'));
      expect(seen.body, contains('B%C3%A4ckerei'));
      // Der Notiztext trägt die neue Öffnungszeit.
      expect(Uri.decodeComponent(seen.body), contains('07:00'));
      expect(seen.headers['Authorization'], isNull);
    });

    test('liest die Kennung auch aus JSON', () async {
      final client = MockClient((_) async => http.Response(
            '{"id": 7, "status": "open"}',
            200,
          ));

      final note = await OsmNotes(services: Services(osm: OsmEndpoints.production), client: client).send(
        _report(),
        locale: 'en',
      );

      expect(note.id, 7);
    });

    test('reicht das Token weiter, wenn eines vorliegt', () async {
      late http.Request seen;
      final client = MockClient((request) async {
        seen = request;
        return http.Response(
          '<osm><note><id>1</id></note></osm>',
          200,
        );
      });

      await OsmNotes(
        services: Services(osm: OsmEndpoints.production),
        client: client,
        token: () => 'secret',
      ).send(
        _report(),
        locale: 'de',
      );

      expect(seen.headers['Authorization'], 'Bearer secret');
    });

    test('429 bedeutet: Adresse ist gerade gesperrt', () async {
      final client = MockClient((_) async => http.Response('', 429));

      expect(
        () => OsmNotes(services: Services(osm: OsmEndpoints.production), client: client).send(_report(), locale: 'de'),
        throwsA(
          isA<OsmNotesException>().having((e) => e.rateLimited, 'rateLimited', true),
        ),
      );
    });

    test('Erfolg ohne Kennung ist ein Protokollfehler, kein HTTP-Fehler',
        () async {
      // Etwa eine Zwischenseite eines Proxys: Status 200, aber keine Notiz.
      final client = MockClient((_) async => http.Response('<html></html>', 200));

      expect(
        () => OsmNotes(services: Services(osm: OsmEndpoints.production), client: client).send(_report(), locale: 'de'),
        throwsA(isA<OsmNotesProtocolException>()),
      );
    });

    test('Stand einer Notiz samt letztem Kommentar', () async {
      late http.Request seen;
      final client = MockClient((request) async {
        seen = request;
        return http.Response(
            '{"properties":{"id":5,"status":"closed",'
            '"closed_at":"2026-11-27 10:00:00 UTC","comments":['
            '{"text":"opened"},{"text":"Bitte Hausnummer prüfen"}]}}',
            200,
          );
      });

      final status = await OsmNotes(
        services: Services(osm: OsmEndpoints.production),
        client: client,
        token: () => 'secret',
      ).status(
        _report(noteId: 5),
      );

      expect(status, isNotNull);
      expect(status!.closed, isTrue);
      expect(status.lastComment, 'Bitte Hausnummer prüfen');
      expect(status.closedAt, isNotNull);
      // Lesen ist öffentlich; das Token bleibt bei schreibenden Anfragen.
      expect(seen.headers['Authorization'], isNull);
    });
  });
}
