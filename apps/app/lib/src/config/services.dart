import '../osm/osm_endpoints.dart';
import 'service_overrides.dart';

/// Alle fremden Dienste an einer Stelle: Photon, Nominatim, Wikipedia,
/// Mangrove und OSM.
///
/// Die App spricht direkt mit öffentlichen Diensten; ein Test gegen einen
/// Spiegel oder den OSM-Dev-Server soll kein Suchen im Code sein. Adapter
/// bekommen **dieses lebende Objekt**, nicht eine Kopie: Wer eine Adresse
/// ändert, wird von der nächsten Anfrage gesehen, ohne Neustart.
/// Vorgabe ist die Produktion, `--dart-define=…` und die Einstellungen under
/// „Externe Dienste" schalten um.
///
/// Bewusst hier und nicht in `packages/core`: dort sind URLs nur Daten, kein
/// Adapterwissen.
class Services {
  /// Nur die übergebenen Werte zählen als eigene Adresse; alles andere kommt
  /// aus [defaultPhotonBase] bzw. den `--dart-define`-Werten.
  Services({
    String? photonBase,
    String? nominatimBase,
    String? wikipediaHostPattern,
    String? mangroveBase,
    String? mangroveUploadBase,
    String? mangroveFilesBase,
    String? osmHistoryBase,
    List<String>? overpassEndpoints,
    OsmEndpoints? osm,
  }) : _overrides = ServiceOverrides(
          photonBase: photonBase,
          nominatimBase: nominatimBase,
          wikipediaHost: wikipediaHostPattern,
          mangroveBase: mangroveBase,
          mangroveUploadBase: mangroveUploadBase,
          mangroveFilesBase: mangroveFilesBase,
          osmWebBase: osm?.webBase,
          osmApiBase: osm?.apiBase,
          osmHistoryBase: osmHistoryBase,
          overpassEndpoints: overpassEndpoints,
        );

  /// Für gespeicherte Sätze Adressen (Start und Import).
  Services.withOverrides(ServiceOverrides overrides)
      : _overrides = overrides;

  ServiceOverrides _overrides;

  /// Die aktiven Abweichungen; Grundlage für Speichern und Export.
  ServiceOverrides get overrides => _overrides;

  void applyOverrides(ServiceOverrides next) => _overrides = next;

  /// `true`, wenn diese Quelle gerade nicht auf der Vorgabe des Baus steht.
  bool isCustom(ServiceSource source) => switch (source) {
        ServiceSource.map => _overrides.mapStyle != null,
        ServiceSource.photon => photonBase != defaultPhotonBase,
        ServiceSource.nominatim => nominatimBase != defaultNominatimBase,
        ServiceSource.wikipedia =>
          wikipediaHostPattern != defaultWikipediaHostPattern,
        ServiceSource.mangrove =>
          mangroveBase != defaultMangroveBase ||
              mangroveUploadBase != defaultMangroveUploadBase ||
              mangroveFilesBase != defaultMangroveFilesBase,
        ServiceSource.osm => osm.webBase != defaultOsm.webBase ||
            osm.apiBase != defaultOsm.apiBase ||
            osmHistoryBase != defaultOsmHistoryBase,
        ServiceSource.overpass =>
          !_sameList(overpassEndpoints, defaultOverpassEndpoints),
      };

  /// Entfernt Werte, die ohnehin die Vorgabe sind – so bleibt „eigene Adresse"
  /// ehrlich und ein Export schlank.
  ServiceOverrides normalizeOverrides(ServiceOverrides next) {
    final probe = Services.withOverrides(next);
    return ServiceOverrides(
      photonBase:
          probe.photonBase == defaultPhotonBase ? null : probe.photonBase,
      nominatimBase: probe.nominatimBase == defaultNominatimBase
          ? null
          : probe.nominatimBase,
      wikipediaHost: probe.wikipediaHostPattern == defaultWikipediaHostPattern
          ? null
          : probe.wikipediaHostPattern,
      mangroveBase: probe.mangroveBase == defaultMangroveBase
          ? null
          : probe.mangroveBase,
      mangroveUploadBase: probe.mangroveUploadBase == defaultMangroveUploadBase
          ? null
          : probe.mangroveUploadBase,
      mangroveFilesBase: probe.mangroveFilesBase == defaultMangroveFilesBase
          ? null
          : probe.mangroveFilesBase,
      osmWebBase: probe.osm.webBase == defaultOsm.webBase
          ? null
          : probe.osm.webBase,
      osmApiBase: probe.osm.apiBase == defaultOsm.apiBase
          ? null
          : probe.osm.apiBase,
      osmHistoryBase: probe.osmHistoryBase == defaultOsmHistoryBase
          ? null
          : probe.osmHistoryBase,
      overpassEndpoints:
          _sameList(probe.overpassEndpoints, defaultOverpassEndpoints)
              ? null
              : probe.overpassEndpoints,
      mapStyle: next.mapStyle,
      mapAttribution:
          next.mapStyle == null ? null : next.mapAttribution,
    );
  }

  /// Zurück auf die Vorgabe des Baus – genau das, was `--dart-define` gesetzt
  /// hat, nicht hartkodierte Produktion.
  void reset(ServiceSource source) {
    final next = normalizeOverrides(_overrides.without(source));
    applyOverrides(next);
  }

  /// Photon-Suche; die API liegt unter `/api/`.
  String get photonBase => _overrides.photonBase ?? defaultPhotonBase;

  /// Nominatim-Details; die API liegt unter `/lookup`, `/reverse`, `/search`.
  String get nominatimBase => _overrides.nominatimBase ?? defaultNominatimBase;

  /// Host der Wikipedia je Sprache. `{lang}` wird ersetzt; ein Spiegel ohne
  /// Sprach-Subdomain setzt hier einen festen Host ein.
  String get wikipediaHostPattern =>
      _overrides.wikipediaHost ?? defaultWikipediaHostPattern;

  /// Mangrove-API.
  String get mangroveBase => _overrides.mangroveBase ?? defaultMangroveBase;

  /// Mangroves Dateidienst: `PUT /` mit einem Multipart-Feld `files` nimmt
  /// Bilder an und antwortet mit ihren base64url-kodierten SHA-256-Hashes.
  String get mangroveUploadBase =>
      _overrides.mangroveUploadBase ?? defaultMangroveUploadBase;

  /// Ablage der angenommenen Bilder; die Adresse ist `<Basis>/<Hash>`.
  String get mangroveFilesBase =>
      _overrides.mangroveFilesBase ?? defaultMangroveFilesBase;

  /// Öffentliche OSM-API für die Historie. Bewusst **Produktion**, auch wenn
  /// Meldungen und Konten auf dem Dev-Server liegen: Die Historie eines realen
  /// Ortes steht nur dort.
  String get osmHistoryBase =>
      _overrides.osmHistoryBase ?? defaultOsmHistoryBase;

  /// Overpass-Endpunkte für den Rückfall der Kategoriensuche. Leer heißt:
  /// kein Rückfall (bewusst so, siehe `docs/plan-private.md`).
  List<String> get overpassEndpoints =>
      _overrides.overpassEndpoints ?? defaultOverpassEndpoints;

  /// Die OSM-Adressen als ein Paar. Bewusst kein gespeicherter Wert: Website
  /// und API sollen sich gemeinsam umstellen lassen, dürfen aber getrennt
  /// abweichen.
  OsmEndpoints get osm => OsmEndpoints(
        webBase: _overrides.osmWebBase ?? defaultOsm.webBase,
        apiBase: _overrides.osmApiBase ?? defaultOsm.apiBase,
      );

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

  static const _photonProduction = 'https://photon.komoot.io';
  static const _nominatimProduction = 'https://nominatim.openstreetmap.org';
  static const _wikipediaProduction = '{lang}.wikipedia.org';
  static const _mangroveProduction = 'https://api.mangrove.reviews';
  static const _mangroveUploadProduction = 'https://upload.mangrove.reviews';
  static const _mangroveFilesProduction = 'https://files.mangrove.reviews';
  static const _osmHistoryProduction = 'https://api.openstreetmap.org';

  /// Die Vorgaben des Baus. „Zurücksetzen" und die Prüfung, ob eine Adresse
  /// wirklich abweicht, rechnen dagegen.
  static String get defaultPhotonBase =>
      _photonBase.isEmpty ? _photonProduction : _photonBase;
  static String get defaultNominatimBase =>
      _nominatimBase.isEmpty ? _nominatimProduction : _nominatimBase;
  static String get defaultWikipediaHostPattern =>
      _wikipediaHost.isEmpty ? _wikipediaProduction : _wikipediaHost;
  static String get defaultMangroveBase =>
      _mangroveBase.isEmpty ? _mangroveProduction : _mangroveBase;
  static String get defaultMangroveUploadBase =>
      _mangroveUploadBase.isEmpty ? _mangroveUploadProduction : _mangroveUploadBase;
  static String get defaultMangroveFilesBase =>
      _mangroveFilesBase.isEmpty ? _mangroveFilesProduction : _mangroveFilesBase;
  static String get defaultOsmHistoryBase =>
      _osmHistoryBase.isEmpty ? _osmHistoryProduction : _osmHistoryBase;
  static List<String> get defaultOverpassEndpoints => _overpassEndpoints.isEmpty
      ? const []
      : [
          for (final endpoint in _overpassEndpoints.split(','))
            if (endpoint.trim().isNotEmpty) endpoint.trim(),
        ];
  static OsmEndpoints get defaultOsm => OsmEndpoints.fromEnvironment();

  /// Ohne `--dart-define` die Vorgaben. Bleibt als sprechender Einstieg für
  /// Tests und Aufrufer, die die Umgebung ausdrücklich wollen.
  static Services fromEnvironment() => Services();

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

  static bool _sameList(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
