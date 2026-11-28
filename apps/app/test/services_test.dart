import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/src/config/services.dart';
import 'package:open_maps/src/osm/osm_endpoints.dart';

void main() {
  const services = Services();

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
    const mirror = Services(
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
}
