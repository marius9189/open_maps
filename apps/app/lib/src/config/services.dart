import '../osm/osm_endpoints.dart';

/// Alle fremden Dienste an einer Stelle: Photon, Nominatim, Wikipedia,
/// Mangrove und OSM.
///
/// Die App spricht direkt mit öffentlichen Diensten; ein Test gegen einen
/// Spiegel oder den OSM-Dev-Server soll kein Suchen im Code sein. Adapter
/// bekommen diese Werte, statt ihre Hosts selbst zu kennen – Vorgabe ist die
/// Produktion, `--dart-define=…` schaltet um.
///
/// Bewusst hier und nicht in `packages/core`: dort sind URLs nur Daten, kein
/// Adapterwissen.
class Services {
  const Services({
    this.photonBase = 'https://photon.komoot.io',
    this.nominatimBase = 'https://nominatim.openstreetmap.org',
    this.wikipediaHostPattern = '{lang}.wikipedia.org',
    this.mangroveBase = 'https://api.mangrove.reviews',
    this.osm = OsmEndpoints.production,
  });

  /// Photon-Suche; die API liegt unter `/api/`.
  final String photonBase;

  /// Nominatim-Details; die API liegt unter `/lookup`, `/reverse`, `/search`.
  final String nominatimBase;

  /// Host der Wikipedia je Sprache. `{lang}` wird ersetzt; ein Spiegel ohne
  /// Sprach-Subdomain setzt hier einen festen Host ein.
  final String wikipediaHostPattern;

  /// Mangrove-API.
  final String mangroveBase;

  final OsmEndpoints osm;

  static const _photonBase = String.fromEnvironment('PHOTON_BASE');
  static const _nominatimBase = String.fromEnvironment('NOMINATIM_BASE');
  static const _wikipediaHost = String.fromEnvironment('WIKIPEDIA_HOST');
  static const _mangroveBase = String.fromEnvironment('MANGROVE_BASE');

  /// Ohne `--dart-define` Produktion. `OSM_HOST` schaltet nur OSM um (Website,
  /// API und OAuth gemeinsam), die übrigen Werte jeweils ihren Dienst.
  static Services fromEnvironment() {
    const defaults = Services();
    return Services(
      photonBase:
          _photonBase.isEmpty ? defaults.photonBase : _photonBase,
      nominatimBase:
          _nominatimBase.isEmpty ? defaults.nominatimBase : _nominatimBase,
      wikipediaHostPattern:
          _wikipediaHost.isEmpty ? defaults.wikipediaHostPattern : _wikipediaHost,
      mangroveBase:
          _mangroveBase.isEmpty ? defaults.mangroveBase : _mangroveBase,
      osm: OsmEndpoints.fromEnvironment(),
    );
  }

  Uri nominatim(String path, [Map<String, String>? query]) =>
      Uri.parse('$nominatimBase$path').replace(queryParameters: query);

  Uri mangrove(String path, [Map<String, String>? query]) =>
      Uri.parse('$mangroveBase$path').replace(queryParameters: query);

  String wikipediaHost(String languageCode) =>
      wikipediaHostPattern.replaceAll('{lang}', languageCode);
}
