import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/src/config/service_overrides.dart';
import 'package:open_maps/src/config/services.dart';
import 'package:open_maps/src/osm/osm_endpoints.dart';

void main() {
  final services = Services();

  test('Adressen werden aus den Basen gebaut', () {
    expect(
      services.nominatim('/lookup', {'osm_ids': 'N1'}).toString(),
      'https://nominatim.openstreetmap.org/lookup?osm_ids=N1',
    );
    expect(
      services.mangrove('/subject/geo%3A1%2C2').path,
      '/subject/geo%3A1%2C2',
    );
    expect(services.wikipediaHost('de'), 'de.wikipedia.org');
  });

  test('ein Spiegel ersetzt nur seinen Dienst', () {
    final mirror = Services(
      photonBase: 'https://photon.example',
      nominatimBase: 'https://nominatim.example',
      mangroveBase: 'https://mangrove.example',
      osm: OsmEndpoints.dev,
    );

    expect(mirror.photonBase, 'https://photon.example');
    expect(mirror.osm.notesUri().host, 'master.apis.dev.openstreetmap.org');
    // Nicht gesetzte Dienste bleiben auf Produktion.
    expect(mirror.wikipediaHost('en'), 'en.wikipedia.org');
  });

  test('ohne defines laeuft OSM auf dem Testserver', () {
    final built = Services.fromEnvironment();

    expect(built.photonBase, services.photonBase);
    expect(built.nominatimBase, services.nominatimBase);
    // Bis auf Weiteres Testdatenbank; Produktion braucht OSM_PRODUCTION.
    expect(built.osm.webBase, OsmEndpoints.dev.webBase);
    expect(built.osm.isProduction, isFalse);
  });

  test('Adressen werden geprüft und normalisiert', () {
    expect(
      normalizeBaseUrl(' https://photon.example/ '),
      'https://photon.example',
    );
    expect(
      normalizeBaseUrl('http://localhost:8080/api/'),
      'http://localhost:8080/api',
    );
    expect(
      () => normalizeBaseUrl('http://photon.example'),
      throwsA(isA<ServiceInputException>()),
    );
    expect(
      () => normalizeBaseUrl('https://user:pass@photon.example'),
      throwsA(isA<ServiceInputException>()),
    );
    expect(
      () => normalizeBaseUrl('https://photon.example/api?x=1'),
      throwsA(isA<ServiceInputException>()),
    );
    expect(normalizeWikipediaHost('{lang}.wikipedia.org'),
        '{lang}.wikipedia.org');
    expect(
      () => normalizeWikipediaHost('https://de.wikipedia.org'),
      throwsA(isA<ServiceInputException>()),
    );
    expect(
      normalizeOverpassList('https://a.example/api\nhttps://b.example/api,'),
      ['https://a.example/api', 'https://b.example/api'],
    );
  });

  test('Overrides überstehen JSON und setzen nur ihre Quelle', () {
    final overrides = ServiceOverrides.tryFromJson({
      'photon': 'https://photon.example',
      'overpass': ['https://overpass.example/api'],
      'wikipediaHost': 'wiki.example',
    });

    expect(overrides, isNotNull);
    expect(overrides!.photonBase, 'https://photon.example');
    expect(overrides.overpassEndpoints, ['https://overpass.example/api']);
    expect(overrides.wikipediaHost, 'wiki.example');

    final round = ServiceOverrides.tryFromJson(overrides.toJson());
    expect(round!.toJson(), overrides.toJson());

    // Ungültiges fällt einzeln heraus, der Rest bleibt.
    final partial = ServiceOverrides.tryFromJson({
      'photon': 'http://photon.example',
      'nominatim': 'https://nominatim.example',
    });
    expect(partial!.photonBase, isNull);
    expect(partial.nominatimBase, 'https://nominatim.example');
  });

  test('eigene Adressen und Zurücksetzen', () {
    final services = Services();
    services.applyOverrides(const ServiceOverrides(
      photonBase: 'https://photon.example',
    ));

    expect(services.isCustom(ServiceSource.photon), isTrue);
    expect(services.isCustom(ServiceSource.wikipedia), isFalse);

    // Die Vorgabe selbst gilt nicht als eigene Adresse.
    final withDefault = services.normalizeOverrides(
      const ServiceOverrides(photonBase: 'https://photon.komoot.io'),
    );
    expect(withDefault.photonBase, isNull);

    services.reset(ServiceSource.photon);
    expect(services.photonBase, Services.defaultPhotonBase);
    expect(services.isCustom(ServiceSource.photon), isFalse);
  });

  test('ein Merge lässt die anderen Quellen unberührt', () {
    final base = const ServiceOverrides(
      photonBase: 'https://photon.example',
      mangroveBase: 'https://mangrove.example',
    );
    final merged = base.merge(
      ServiceSource.nominatim,
      const ServiceOverrides(nominatimBase: 'https://nominatim.example'),
    );

    expect(merged.photonBase, 'https://photon.example');
    expect(merged.mangroveBase, 'https://mangrove.example');
    expect(merged.nominatimBase, 'https://nominatim.example');
    expect(merged.without(ServiceSource.photon).photonBase, isNull);
  });

  test('eigene Quellenangabe gehört zum eigenen Stil', () {
    final withStyle = const ServiceOverrides().merge(
      ServiceSource.map,
      const ServiceOverrides(
        mapStyle: 'https://tiles.example/style.json',
        mapAttribution: '© OpenStreetMap-Mitwirkende',
      ),
    );
    expect(withStyle.mapAttribution, '© OpenStreetMap-Mitwirkende');

    final round = ServiceOverrides.tryFromJson(withStyle.toJson());
    expect(round!.mapAttribution, '© OpenStreetMap-Mitwirkende');

    // Ein Preset bringt seine Angabe selbst mit; die eigene fällt weg.
    final preset = withStyle.merge(
      ServiceSource.map,
      const ServiceOverrides(mapStyle: 'openfreemap-dark'),
    );
    expect(preset.mapAttribution, isNull);

    final reset = withStyle.without(ServiceSource.map);
    expect(reset.mapStyle, isNull);
    expect(reset.mapAttribution, isNull);

    // Eine Angabe ohne Stil ist sinnlos und wird verworfen.
    final normalized = Services().normalizeOverrides(
      const ServiceOverrides(mapAttribution: '© irgendwer'),
    );
    expect(normalized.mapAttribution, isNull);
  });
}
