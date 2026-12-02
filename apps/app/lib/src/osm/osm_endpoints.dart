import 'package:open_maps_core/open_maps_core.dart';

/// Alle Adressen zu OpenStreetMap an einer Stelle.
///
/// Produktion und Dev-Server unterscheiden sich nur in den Hosts; Website,
/// API und OAuth liegen je Umgebung auf demselben Host (Produktion: `www` für
/// die Website, `api` für die Daten). Ein `--dart-define=OSM_HOST=…` schaltet
/// alles gemeinsam um – Notizen, Anmeldung, Notiz- und Editor-Link.
///
/// Die URLs bleiben Daten, kein Code in `packages/core`; hier liegt der
/// Adapter, der sie baut.
class OsmEndpoints {
  const OsmEndpoints({required this.webBase, required this.apiBase});

  /// Website und OAuth: `https://www.openstreetmap.org`.
  final String webBase;

  /// Editier-API: `https://api.openstreetmap.org`.
  final String apiBase;

  static const production = OsmEndpoints(
    webBase: 'https://www.openstreetmap.org',
    apiBase: 'https://api.openstreetmap.org',
  );

  /// Eigene Datenbank, eigene Konten, eigene OAuth-Anwendungen. Für Tests
  /// gedacht, damit nichts auf openstreetmap.org landet.
  static const dev = OsmEndpoints(
    webBase: 'https://master.apis.dev.openstreetmap.org',
    apiBase: 'https://master.apis.dev.openstreetmap.org',
  );

  static const _host = String.fromEnvironment('OSM_HOST');
  static const _production = bool.fromEnvironment('OSM_PRODUCTION');

  /// **Standard ist der Dev-Server**, bis auf Weiteres: Meldungen und Links
  /// zeigen auf die Testdatenbank. Produktion nur ausdrücklich mit
  /// `--dart-define=OSM_PRODUCTION=true` (dann gehören auch die OAuth-Client-ID
  /// und die Redirect-URI zu Produktion). `OSM_HOST` setzt einen eigenen Host
  /// für Website und API gemeinsam.
  static OsmEndpoints fromEnvironment() {
    if (_host.isNotEmpty) {
      return OsmEndpoints(webBase: 'https://$_host', apiBase: 'https://$_host');
    }
    return _production ? production : dev;
  }

  bool get isProduction => webBase == production.webBase;

  Uri notesUri() => Uri.parse('$apiBase/api/0.6/notes');

  Uri noteJsonUri(int id) => Uri.parse('$apiBase/api/0.6/notes/$id.json');

  Uri userDetailsUri() => Uri.parse('$apiBase/api/0.6/user/details.json');

  Uri authorizeUri(Map<String, String> parameters) =>
      Uri.parse('$webBase/oauth2/authorize').replace(queryParameters: parameters);

  Uri tokenUri() => Uri.parse('$webBase/oauth2/token');

  Uri revokeUri() => Uri.parse('$webBase/oauth2/revoke');

  /// Öffentlicher Link auf eine Notiz.
  Uri noteUri(int id) => Uri.parse('$webBase/note/$id');

  /// Link auf das Objekt selbst, etwa im Info-Block.
  Uri objectUri(String type, int id) => Uri.parse('$webBase/$type/$id');

  /// Prüft einen Notiz-Link, bevor die App ihn öffnet.
  ///
  /// Die URL kann aus einem importierten Datenbestand stammen. Ohne Prüfung
  /// würde die App jedes Schema starten, das `url_launcher` kennt – auch eines,
  /// das im Browser Code in der App-Herkunft ausführt. Erlaubt ist deshalb nur
  /// eine Notiz auf dem konfigurierten Host – im selben Schema, in dem die
  /// App den Server anspricht. Ein selbst betriebener Testserver darf
  /// `http://localhost` sein; alles andere bleibt HTTPS.
  Uri? safeNoteUri(String? value) {
    if (value == null) return null;
    final uri = Uri.tryParse(value.trim());
    if (uri == null) return null;
    final base = Uri.tryParse(webBase);
    if (base == null) return null;
    if (uri.scheme != base.scheme) return null;
    if (uri.scheme != 'https' && uri.scheme != 'http') return null;
    if (!uri.hasAuthority || uri.userInfo.isNotEmpty) return null;
    if (uri.host != base.host) return null;
    if (uri.hasQuery || uri.hasFragment) return null;
    if (!RegExp(r'^/note/\d+/?$').hasMatch(uri.path)) return null;
    return uri;
  }

  /// Link in den OSM-Editor für ein bekanntes Objekt.
  ///
  /// iD öffnet an der Position und mit dem Objekt ausgewählt. Ein Konto braucht
  /// es erst beim Speichern – der Link ist harmlos und darf auch anonym
  /// angeboten werden. `null`, wenn Art oder Kennung fehlen.
  Uri? editUri({
    required String? type,
    required int? id,
    required GeoPoint point,
    int zoom = 19,
  }) {
    final kind = type;
    if (id == null || id <= 0 || kind == null) return null;
    if (kind != 'node' && kind != 'way' && kind != 'relation') return null;
    return Uri.parse('$webBase/edit').replace(
      queryParameters: {kind: '$id'},
      fragment: 'map=$zoom/${point.lat.toStringAsFixed(5)}/'
          '${point.lon.toStringAsFixed(5)}',
    );
  }
}
