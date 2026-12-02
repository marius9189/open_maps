import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_maps/l10n/generated/app_localizations.dart';
import 'package:open_maps/src/config/service_overrides.dart';
import 'package:open_maps/src/config/service_probe.dart';
import 'package:open_maps/src/config/services.dart';
import 'package:open_maps/src/osm/osm_endpoints.dart';
import 'package:open_maps/src/settings/services_page.dart';
import 'package:open_maps_core/open_maps_core.dart';

const _profile = ProviderProfile(
  id: 'test',
  label: 'Test',
  style: 'https://tiles.example/style.json',
  attribution: '',
);

void main() {
  Future<void> pump(
    WidgetTester tester,
    Services services, {
    ServiceProbe? probe,
    bool osmSignedIn = false,
    Future<bool> Function(
      ServiceSource,
      ServiceOverrides, {
      required bool signOutConfirmed,
    })? onApply,
    Future<bool> Function(
      ServiceSource, {
      required bool signOutConfirmed,
    })? onReset,
  }) =>
      tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ServicesPage(
                services: services,
                profile: _profile,
                defaultProfile: _profile,
                probe: probe,
                osmSignedIn: osmSignedIn,
                onApply: onApply ??
                    (source, candidate, {required signOutConfirmed}) async =>
                        true,
                onReset: onReset ??
                    (source, {required signOutConfirmed}) async => true,
              ),
            ),
          ),
        ),
      );

  testWidgets('nennt die tatsächlich eingestellten Adressen', (tester) async {
    await pump(
      tester,
      Services(
        photonBase: 'https://photon.example',
        nominatimBase: 'https://nominatim.example',
        mangroveBase: 'https://mangrove.example',
        overpassEndpoints: ['https://overpass.example/api'],
        osm: OsmEndpoints.dev,
      ),
    );

    expect(find.text('Externe Dienste'), findsNothing); // Titel setzt das Blatt
    expect(find.textContaining('photon.example'), findsOneWidget);
    expect(find.textContaining('nominatim.example'), findsOneWidget);
    expect(find.textContaining('mangrove.example'), findsWidgets);
    expect(find.textContaining('overpass.example'), findsOneWidget);
    expect(find.textContaining('tiles.example/style.json'), findsOneWidget);
    expect(
      find.textContaining('master.apis.dev.openstreetmap.org'),
      findsOneWidget,
    );
  });

  testWidgets('weist auf den Testserver hin', (tester) async {
    await pump(tester, Services(osm: OsmEndpoints.dev));

    expect(find.text('Testserver'), findsOneWidget);
    expect(find.textContaining('Testdatenbank'), findsOneWidget);
  });

  testWidgets('ohne Overpass-Endpunkt steht das ausdrücklich da',
      (tester) async {
    await pump(tester, Services(osm: OsmEndpoints.production));

    expect(find.text('Produktion'), findsOneWidget);
    expect(find.text('kein Endpunkt eingetragen'), findsOneWidget);
  });

  testWidgets('eigene Adresse ist markiert und lässt sich zurücksetzen',
      (tester) async {
    final services = Services(photonBase: 'https://photon.example');
    ServiceSource? reset;
    await pump(
      tester,
      services,
      onReset: (source, {required bool signOutConfirmed}) async {
        reset = source;
        services.applyOverrides(services.overrides.without(source));
        return true;
      },
    );

    expect(find.text('eigene Adresse'), findsOneWidget);
    // Karte, Suche, …: der Knopf der Photon-Zeile ist der zweite.
    await tester.tap(
      find.widgetWithIcon(IconButton, Icons.settings_backup_restore).at(1),
    );
    await tester.pumpAndSettle();

    expect(reset, ServiceSource.photon);
    expect(find.textContaining('photon.komoot.io'), findsOneWidget);
  });

  testWidgets('OSM-Serverwechsel verlangt Zustimmung zum Abmelden',
      (tester) async {
    final services = Services(osm: OsmEndpoints.dev);
    var applied = false;
    final probe = ServiceProbe(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/capabilities')) {
          return http.Response('<osm version="0.6"/>', 200);
        }
        return http.Response('<html></html>', 200);
      }),
    );
    await pump(
      tester,
      services,
      probe: probe,
      osmSignedIn: true,
      onApply: (source, candidate, {required bool signOutConfirmed}) async {
        applied = true;
        return true;
      },
    );

    // Karte, Suche, Details, Wikipedia, Mangrove, OSM, Overpass: OSM ist der
    // sechste Eintrag.
    final osmEdit = find.byTooltip('Adresse ändern').at(4);
    await tester.ensureVisible(osmEdit);
    await tester.tap(osmEdit);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).at(0),
      'https://osm.example',
    );
    await tester.enterText(
      find.byType(TextField).at(1),
      'https://osm.example',
    );
    await tester.tap(find.text('Testen & speichern'));
    // Der Fortschrittskreis läuft weiter, solange die Rückfrage offen ist;
    // pumpAndSettle würde deshalb nie zur Ruhe kommen.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('OSM-Server wechseln?').evaluate().isNotEmpty) break;
    }

    expect(find.text('OSM-Server wechseln?'), findsOneWidget);
    await tester.tap(find.text('Nicht übernehmen'));
    await tester.pumpAndSettle();

    expect(applied, isFalse);
    expect(find.textContaining('Anmeldung bleibt'), findsOneWidget);
    expect(services.osm.webBase, OsmEndpoints.dev.webBase);
  });

  testWidgets('ein fehlgeschlagener Test lässt die alte Adresse stehen',
      (tester) async {
    final services = Services(photonBase: 'https://photon.example');
    var applied = false;
    final probe = ServiceProbe(
      client: MockClient((_) async => http.Response('nope', 500)),
    );
    await pump(
      tester,
      services,
      probe: probe,
      onApply: (source, candidate, {required bool signOutConfirmed}) async {
        applied = true;
        return true;
      },
    );

    await tester.tap(find.byTooltip('Adresse ändern').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'https://photon.neu');
    await tester.tap(find.text('Testen & speichern'));
    await tester.pumpAndSettle();

    expect(applied, isFalse);
    expect(find.textContaining('antwortet mit 500'), findsOneWidget);
    expect(services.photonBase, 'https://photon.example');
  });
}
