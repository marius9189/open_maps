import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'service_overrides.dart';
import 'services.dart';

/// Warum eine Adresse nicht übernommen wurde. Der Code ist roh; die Oberfläche
/// übersetzt ihn über `l10n`.
enum ServiceProbeIssue {
  /// Netz, DNS, Zeitüberschreitung oder CORS – im Browser nicht zu trennen.
  unreachable,
  status,
  content,

  /// Ein Kartenstil ohne Quellenangabe; er darf so nicht verwendet werden.
  attribution,
}

/// Ein Hinweis, der die Übernahme nicht verhindert.
enum ServiceProbeWarning {
  /// Der Stil lädt Teile über `http`; der Browser blockt das womöglich.
  insecureAssets,
}

/// Was an einer Adresse erwartet wurde. Damit sagt eine Fehlermeldung, *was*
/// fehlt, statt nur „passt nicht".
enum ServiceExpectation {
  photon,
  nominatim,
  wikipedia,
  mangrove,
  osm,
  overpass,
  mapStyle,
}

class ServiceProbeResult {
  const ServiceProbeResult.success({this.warning})
      : issue = null,
        statusCode = null,
        endpoint = null,
        expected = null;

  const ServiceProbeResult.failure(
    this.issue, {
    this.statusCode,
    this.endpoint,
    this.expected,
  }) : warning = null;

  final ServiceProbeIssue? issue;
  final int? statusCode;

  /// Die geprüfte Adresse (mit Pfad), damit die Meldung sagt, **welche** der
  /// mehreren Adressen einer Quelle nicht stimmt.
  final String? endpoint;

  final ServiceExpectation? expected;
  final ServiceProbeWarning? warning;

  bool get ok => issue == null;
}

/// Prüft eine Adresse mit einem harmlosen Leseaufruf, bevor sie gespeichert
/// wird.
///
/// Die Aufrufe sind bewusst klein: eine Suchanfrage, eine Capabilities-Abfrage,
/// ein Stil-Download. Nichts wird geschrieben. Schlägt die Prüfung fehl, bleibt
/// die alte Adresse stehen – die Oberfläche fragt nie „trotzdem speichern".
class ServiceProbe {
  ServiceProbe({
    http.Client? client,
    this.timeout = const Duration(seconds: 12),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final Duration timeout;

  Future<ServiceProbeResult> check(
    ServiceSource source,
    Services services,
  ) {
    return switch (source) {
      ServiceSource.photon => _checkPhoton(services),
      ServiceSource.nominatim => _checkNominatim(services),
      ServiceSource.wikipedia => _checkWikipedia(services),
      ServiceSource.mangrove => _checkMangrove(services),
      ServiceSource.osm => _checkOsm(services),
      ServiceSource.overpass => _checkOverpass(services),
      // Kartenstil: die Adresse steht nicht in `Services`, sondern in den
      // Overrides; der Aufrufer kennt sie.
      ServiceSource.map => throw ArgumentError(
          'Kartenstil über checkMapStyle prüfen',
        ),
    };
  }

  Future<ServiceProbeResult> _checkPhoton(Services services) {
    return _checkJson(
      Uri.parse('${services.photonBase}/api/').replace(
        queryParameters: {'q': 'test', 'limit': '1'},
      ),
      (data) => data is Map && data['features'] is List,
      ServiceExpectation.photon,
    );
  }

  Future<ServiceProbeResult> _checkNominatim(Services services) {
    return _checkJson(
      Uri.parse('${services.nominatimBase}/search').replace(
        queryParameters: {'q': 'test', 'format': 'jsonv2', 'limit': '1'},
      ),
      (data) => data is List,
      ServiceExpectation.nominatim,
    );
  }

  Future<ServiceProbeResult> _checkWikipedia(Services services) {
    return _checkJson(
      Uri.parse('https://${services.wikipediaHost('de')}/w/api.php')
          .replace(queryParameters: {
        'action': 'query',
        'meta': 'siteinfo',
        'format': 'json',
        'formatversion': '2',
      }),
      (data) => data is Map && data['query'] is Map,
      ServiceExpectation.wikipedia,
    );
  }

  Future<ServiceProbeResult> _checkMangrove(Services services) async {
    final reviews = await _checkJson(
      services.mangrove('/reviews', {'limit': '1'}),
      (data) => data is Map && data['reviews'] is List,
      ServiceExpectation.mangrove,
    );
    if (!reviews.ok) return reviews;

    // Der Dateidienst wird nur als Bildadresse benutzt – `<img>` braucht kein
    // CORS, eine Prüfung per XHR würde dort also falsch scheitern. Geprüft
    // wird der Upload-Host, den die App wirklich per XHR anspricht.
    return _checkReachable(
      Uri.parse('${services.mangroveUploadBase}/'),
      method: 'OPTIONS',
    );
  }

  Future<ServiceProbeResult> _checkOsm(Services services) async {
    final endpoints = services.osm;
    final api = await _checkCapabilities(
      Uri.parse('${endpoints.apiBase}/api/0.6/capabilities'),
    );
    if (!api.ok) return api;

    // Die Website wird nicht per XHR geprüft: openstreetmap.org erlaubt kein
    // CORS, und die App ruft sie nur als Link und für die OAuth-Weiterleitung
    // auf. Ein XHR-Test würde dort immer „nicht erreichbar" melden.
    return _checkCapabilities(
      Uri.parse('${services.osmHistoryBase}/api/0.6/capabilities'),
    );
  }

  /// Die Capabilities-Abfrage antwortet je nach `Accept` als JSON oder XML.
  /// Ein fester Blick auf `<osm` war der Fehler: mit
  /// `Accept: application/json` schickt OSM JSON, die Prüfung hätte jede
  /// gültige Adresse abgelehnt.
  Future<ServiceProbeResult> _checkCapabilities(Uri uri) async {
    final (response, failure) = await _get(uri);
    if (failure != null) return failure;
    final data = _decode(response!.bodyBytes);
    if (data is Map && data['version'] == '0.6') {
      return const ServiceProbeResult.success();
    }
    if (utf8
        .decode(response.bodyBytes, allowMalformed: true)
        .toLowerCase()
        .contains('<osm')) {
      return const ServiceProbeResult.success();
    }
    return ServiceProbeResult.failure(
      ServiceProbeIssue.content,
      endpoint: uri.toString(),
      expected: ServiceExpectation.osm,
    );
  }

  Future<ServiceProbeResult> _checkOverpass(Services services) async {
    final endpoints = services.overpassEndpoints;
    if (endpoints.isEmpty) {
      return const ServiceProbeResult.failure(
        ServiceProbeIssue.content,
        expected: ServiceExpectation.overpass,
      );
    }
    for (final endpoint in endpoints) {
      final uri = Uri.parse(endpoint).replace(queryParameters: {
        'data': '[out:json][timeout:5];node(1);out;',
      });
      final result = await _checkJson(
        uri,
        (data) => data is Map && data['elements'] is List,
        ServiceExpectation.overpass,
      );
      if (!result.ok) return result;
    }
    return const ServiceProbeResult.success();
  }

  /// Prüft einen Kartenstil: JSON, Version 8, Quellen vorhanden und mindestens
  /// eine Quellenangabe. Letzteres ist keine Formalie – ohne sie zeigt die App
  /// eine Karte ohne Urhebervermerk.
  ///
  /// [fallbackAttribution] ist die Angabe aus unserem eigenen Profil: Die
  /// OpenFreeMap-Stile tragen keine im JSON, die App zeigt sie aus dem Profil.
  /// Bei einer eigenen Adresse ist das Feld leer – dann muss der Stil selbst
  /// eine Quellenangabe mitbringen.
  Future<ServiceProbeResult> checkMapStyle(
    String url, {
    String fallbackAttribution = '',
  }) async {
    final (response, failure) = await _get(Uri.parse(url));
    if (failure != null) return failure;
    final data = _decode(response!.bodyBytes);
    if (data is! Map || data['version'] != 8) {
      return ServiceProbeResult.failure(
        ServiceProbeIssue.content,
        endpoint: url,
        expected: ServiceExpectation.mapStyle,
      );
    }
    final sources = data['sources'];
    if (sources is! Map || sources.isEmpty) {
      return ServiceProbeResult.failure(
        ServiceProbeIssue.content,
        endpoint: url,
        expected: ServiceExpectation.mapStyle,
      );
    }
    var attributed = false;
    for (final source in sources.values) {
      if (source is Map) {
        final attribution = source['attribution'];
        if (attribution is String && attribution.trim().isNotEmpty) {
          attributed = true;
          break;
        }
      }
    }
    if (!attributed && fallbackAttribution.trim().isEmpty) {
      return ServiceProbeResult.failure(
        ServiceProbeIssue.attribution,
        endpoint: url,
      );
    }
    return ServiceProbeResult.success(
      warning: _hasInsecureAssets(data)
          ? ServiceProbeWarning.insecureAssets
          : null,
    );
  }

  Future<ServiceProbeResult> _checkJson(
    Uri uri,
    bool Function(Object? data) accept,
    ServiceExpectation expected,
  ) async {
    final (response, failure) = await _get(uri);
    if (failure != null) return failure;
    final data = _decode(response!.bodyBytes);
    if (!accept(data)) {
      return ServiceProbeResult.failure(
        ServiceProbeIssue.content,
        endpoint: uri.toString(),
        expected: expected,
      );
    }
    return const ServiceProbeResult.success();
  }

  /// Nur „der Host antwortet": alles unter 500 zählt, auch 401 oder 405.
  Future<ServiceProbeResult> _checkReachable(
    Uri uri, {
    String method = 'GET',
  }) async {
    try {
      final request = http.Request(method, uri);
      if (method == 'GET') request.headers['Accept'] = 'text/html,*/*';
      final response = await _client.send(request).timeout(timeout);
      await response.stream.drain<void>();
      if (response.statusCode >= 500) {
        return ServiceProbeResult.failure(
          ServiceProbeIssue.status,
          statusCode: response.statusCode,
          endpoint: uri.toString(),
        );
      }
      return const ServiceProbeResult.success();
    } on TimeoutException {
      return ServiceProbeResult.failure(
        ServiceProbeIssue.unreachable,
        endpoint: uri.toString(),
      );
    } catch (_) {
      return ServiceProbeResult.failure(
        ServiceProbeIssue.unreachable,
        endpoint: uri.toString(),
      );
    }
  }

  /// Antwort oder ein fertiges Fehlerergebnis – nie eine Ausnahme nach außen.
  Future<(http.Response?, ServiceProbeResult?)> _get(Uri uri) async {
    try {
      final response = await _client
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(timeout);
      if (response.statusCode != 200) {
        return (
          null,
          ServiceProbeResult.failure(
            ServiceProbeIssue.status,
            statusCode: response.statusCode,
            endpoint: uri.toString(),
          ),
        );
      }
      return (response, null);
    } on TimeoutException {
      return (
        null,
        ServiceProbeResult.failure(
          ServiceProbeIssue.unreachable,
          endpoint: uri.toString(),
        ),
      );
    } catch (_) {
      return (
        null,
        ServiceProbeResult.failure(
          ServiceProbeIssue.unreachable,
          endpoint: uri.toString(),
        ),
      );
    }
  }

  Object? _decode(List<int> bytes) {
    // `allowMalformed`: manche Server deklarieren keinen Zeichensatz und
    // schicken trotzdem UTF-8. Ein einzelnes falsches Byte darf die Prüfung
    // nicht als „falscher Dienst" erscheinen lassen.
    try {
      return jsonDecode(utf8.decode(bytes, allowMalformed: true));
    } on FormatException {
      return null;
    }
  }

  /// Sucht rekursiv nach `http://`-Adressen außerhalb von `localhost`.
  bool _hasInsecureAssets(Object? node, [int depth = 0]) {
    if (depth > 24) return false;
    if (node is String) {
      if (!node.startsWith('http://')) return false;
      final host = Uri.tryParse(node)?.host.toLowerCase() ?? '';
      return host != 'localhost' &&
          host != '127.0.0.1' &&
          host != '::1' &&
          host != '[::1]';
    }
    if (node is Map) {
      for (final value in node.values) {
        if (_hasInsecureAssets(value, depth + 1)) return true;
      }
      return false;
    }
    if (node is List) {
      for (final value in node) {
        if (_hasInsecureAssets(value, depth + 1)) return true;
      }
      return false;
    }
    return false;
  }
}
