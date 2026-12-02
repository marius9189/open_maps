import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_maps/src/config/services.dart';
import 'package:open_maps/src/osm/osm_auth.dart';
import 'package:open_maps/src/osm/osm_endpoints.dart';
import 'package:open_maps/src/storage/settings_store.dart';

class _MemorySettings implements SettingsStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

void main() {
  group('OsmAuth', () {
    test('löst den Rücksprung ein und holt den Namen', () async {
      final settings = _MemorySettings()
        ..values['osm.pending.state'] = 'state-1'
        ..values['osm.pending.verifier'] = 'verifier-1';
      final auth = OsmAuth(
        settings: settings,
        services: Services(osm: OsmEndpoints.production),
        config: const OsmAuthConfig(
          clientId: 'client',
          redirectUri: 'https://app.example/',
        ),
        client: MockClient((request) async {
          if (request.url.path == '/oauth2/token') {
            expect(request.body, contains('code=abc'));
            expect(request.body, contains('code_verifier=verifier-1'));
            return http.Response('{"access_token":"tok"}', 200);
          }
          if (request.url.path == '/api/0.6/user/details.json') {
            expect(request.headers['Authorization'], 'Bearer tok');
            return http.Response('{"user":{"display_name":"ada_maps"}}', 200);
          }
          return http.Response('', 404);
        }),
      );

      final ok = await auth.handleRedirect(
        Uri.parse('https://app.example/?code=abc&state=state-1'),
      );

      expect(ok, isTrue);
      expect(auth.isSignedIn, isTrue);
      expect(auth.username, 'ada_maps');
      expect(settings.values['osm.token'], 'tok');
      // Ein Rücksprung lässt keinen offenen Zustand zurück.
      expect(settings.values['osm.pending.state'], '');
    });

    test('fremder state wird abgelehnt', () async {
      final settings = _MemorySettings()
        ..values['osm.pending.state'] = 'state-1'
        ..values['osm.pending.verifier'] = 'verifier-1';
      final auth = OsmAuth(
        settings: settings,
        services: Services(osm: OsmEndpoints.production),
        config: const OsmAuthConfig(
          clientId: 'client',
          redirectUri: 'https://app.example/',
        ),
        client: MockClient((_) async => http.Response('', 500)),
      );

      final ok = await auth.handleRedirect(
        Uri.parse('https://app.example/?code=abc&state=andere'),
      );

      expect(ok, isFalse);
      expect(auth.isSignedIn, isFalse);
    });

    test('ohne Konfiguration gibt es keine Anmeldung', () {
      final auth = OsmAuth(
        settings: _MemorySettings(),
        services: Services(osm: OsmEndpoints.production),
      );

      expect(auth.isConfigured, isFalse);
      expect(auth.isSignedIn, isFalse);
    });

    test('ein ungültiges Token wird verworfen, nicht weiterverwendet',
        () async {
      final settings = _MemorySettings()..values['osm.token'] = 'alt';
      final auth = OsmAuth(
        settings: settings,
        services: Services(osm: OsmEndpoints.production),
      );
      await auth.load();
      expect(auth.isSignedIn, isTrue);

      await auth.invalidate();

      expect(auth.isSignedIn, isFalse);
      expect(settings.values['osm.token'], '');
    });
  });
}
