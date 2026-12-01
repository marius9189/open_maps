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
    this.mangroveUploadBase = 'https://upload.mangrove.reviews',
    this.mangroveFilesBase = 'https://files.mangrove.reviews',
    this.osmHistoryBase = 'https://api.openstreetmap.org',
    this.overpassEndpoints = const [],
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

  /// Mangroves Dateidienst: `PUT /` mit einem Multipart-Feld `files` nimmt
  /// Bilder an und antwortet mit ihren base64url-kodierten SHA-256-Hashes.
  final String mangroveUploadBase;

  /// Ablage der angenommenen Bilder; die Adresse ist `<Basis>/<Hash>`.
  final String mangroveFilesBase;

  /// Öffentliche OSM-API für die Historie. Bewusst **Produktion**, auch wenn
  /// Meldungen und Konten auf dem Dev-Server liegen: Die Historie eines realen
  /// Ortes steht nur dort.
  final String osmHistoryBase;

  /// Overpass-Endpunkte für den Rückfall der Kategoriensuche. Leer heißt:
  /// kein Rückfall (bewusst so, siehe `docs/plan-private.md`).
  final List<String> overpassEndpoints;

  final OsmEndpoints osm;

  static const _photonBase = String.fromEnvironment('PHOTON_BASE');
  static const _nominatimBase = String.fromEnvironment('NOMINATIM_BASE');
  static const _wikipediaHost = String.fromEnvironment('WIKIPEDIA_HOST');
  static const _mangroveBase = String.fromEnvironment('MANGROVE_BASE');
  static const _mangroveUploadBase =
      String.fromEnvironment('MANGROVE_UPLOAD_BASE');
  static const _mangroveFilesBase =
      String.fromEnvironment('MANGROVE_FILES_BASE');
  static const _osmHistoryBase = String.fromEnvironment('OSM_HISTORY_BASE');
  static const _overpassEndpoints = String.fromEnvironment('OVERPASS_ENDPOINTS');

  /// Ohne `--dart-define` die Vorgaben. `OSM_PRODUCTION` schaltet OSM auf
  /// Produktion (Standard ist der Dev-Server), `OSM_HOST` auf einen eigenen;
  /// die übrigen Angaben setzen jeweils ihren Dienst.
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
      mangroveUploadBase: _mangroveUploadBase.isEmpty
          ? defaults.mangroveUploadBase
          : _mangroveUploadBase,
      mangroveFilesBase: _mangroveFilesBase.isEmpty
          ? defaults.mangroveFilesBase
          : _mangroveFilesBase,
      osmHistoryBase:
          _osmHistoryBase.isEmpty ? defaults.osmHistoryBase : _osmHistoryBase,
      overpassEndpoints: _overpassEndpoints.isEmpty
          ? defaults.overpassEndpoints
          : [
              for (final endpoint in _overpassEndpoints.split(','))
                if (endpoint.trim().isNotEmpty) endpoint.trim(),
            ],
      osm: OsmEndpoints.fromEnvironment(),
    );
  }

  Uri nominatim(String path, [Map<String, String>? query]) =>
      Uri.parse('$nominatimBase$path').replace(queryParameters: query);

  Uri mangrove(String path, [Map<String, String>? query]) =>
      Uri.parse('$mangroveBase$path').replace(queryParameters: query);

  /// Der Upload-Endpunkt des Dateidienstes.
  Uri mangroveUpload([String path = '/']) =>
      Uri.parse('$mangroveUploadBase$path');

  /// Die öffentliche Adresse eines hochgeladenen Bildes.
  String mangroveImage(String hash) => '$mangroveFilesBase/$hash';

  /// Historie eines OSM-Objekts.
  Uri osmHistory(String type, int id) =>
      Uri.parse('$osmHistoryBase/api/0.6/$type/$id/history.json');

  String wikipediaHost(String languageCode) =>
      wikipediaHostPattern.replaceAll('{lang}', languageCode);
}
