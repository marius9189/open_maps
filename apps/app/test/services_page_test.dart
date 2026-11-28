import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/l10n/generated/app_localizations.dart';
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
  Future<void> pump(WidgetTester tester, Services services) =>
      tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ServicesPage(services: services, profile: _profile),
            ),
          ),
        ),
      );

  testWidgets('nennt die tatsächlich eingestellten Adressen', (tester) async {
    await pump(
      tester,
      const Services(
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
    expect(find.textContaining('mangrove.example'), findsOneWidget);
    expect(find.textContaining('overpass.example'), findsOneWidget);
    expect(find.textContaining('tiles.example/style.json'), findsOneWidget);
    expect(find.textContaining('master.apis.dev.openstreetmap.org'), findsOneWidget);
  });

  testWidgets('weist auf den Testserver hin', (tester) async {
    await pump(tester, const Services(osm: OsmEndpoints.dev));

    expect(find.text('Testserver'), findsOneWidget);
    expect(find.textContaining('Testdatenbank'), findsOneWidget);
  });

  testWidgets('ohne Overpass-Endpunkt steht das ausdrücklich da',
      (tester) async {
    await pump(tester, const Services(osm: OsmEndpoints.production));

    expect(find.text('Produktion'), findsOneWidget);
    expect(find.text('kein Endpunkt eingetragen'), findsOneWidget);
  });
}
