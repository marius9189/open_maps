import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:open_maps_core/open_maps_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../storage/settings_store.dart';

/// Werte, die eine Anwendung bei OpenStreetMap braucht. Ohne sie bleibt der
/// ganze Anmeldeweg aus – der Abschnitt in den Einstellungen erklärt das.
class OsmAuthConfig {
  const OsmAuthConfig({required this.clientId, required this.redirectUri});

  final String clientId;
  final String redirectUri;

  static const _clientId = String.fromEnvironment('OSM_CLIENT_ID');
  static const _redirectUri = String.fromEnvironment('OSM_REDIRECT_URI');

  /// `null`, solange der Bau keine OAuth-Anwendung kennt. Dann gibt es keine
  /// Anmeldung – aber auch keinen toten Knopf, der ins Leere führt.
  static OsmAuthConfig? fromEnvironment() =>
      _clientId.isEmpty || _redirectUri.isEmpty
          ? null
          : const OsmAuthConfig(
              clientId: _clientId,
              redirectUri: _redirectUri,
            );
}

/// Anmeldung bei OpenStreetMap über OAuth 2.0 mit PKCE.
///
/// Öffentlicher Client: kein Secret, der Schutz ist das Verifier/Challenge-
/// Paar. Das Token liegt in der lokalen Ablage, nicht im Datenexport – es ist
/// ein Zugangsmittel. „Abmelden" widerruft es bei OSM.
class OsmAuth extends ChangeNotifier {
  OsmAuth({
    required SettingsStore settings,
    OsmAuthConfig? config,
    http.Client? client,
  })  : _settings = settings,
        _config = config,
        _client = client ?? http.Client();

  static const authorizeUrl = 'https://www.openstreetmap.org/oauth2/authorize';
  static const tokenUrl = 'https://www.openstreetmap.org/oauth2/token';
  static const revokeUrl = 'https://www.openstreetmap.org/oauth2/revoke';
  static const _api = 'https://api.openstreetmap.org';
  static const scopes = 'write_notes read_prefs';

  static const _tokenKey = 'osm.token';
  static const _usernameKey = 'osm.username';
  static const _stateKey = 'osm.pending.state';
  static const _verifierKey = 'osm.pending.verifier';

  final SettingsStore _settings;
  final OsmAuthConfig? _config;
  final http.Client _client;

  String? _token;
  String? _username;

  OsmAuthConfig? get config => _config;
  bool get isConfigured => _config != null;
  bool get isSignedIn => _token != null;
  String? get username => _username;

  /// Das Token für den Notes-Client. `null` heißt: anonym senden.
  String? get token => _token;

  Future<void> load() async {
    _token = _emptyToNull(await _settings.read(_tokenKey));
    _username = _emptyToNull(await _settings.read(_usernameKey));
  }

  /// Öffnet die OSM-Anmeldung. Vorher wird der Zustand gespeichert; ein
  /// abgebrochener Login hinterlässt nichts, was schadet.
  Future<bool> signIn() async {
    final config = _config;
    if (config == null) return false;

    final verifier = Pkce.verifier();
    final state = Pkce.verifier(bytes: 16);
    await _settings.write(_stateKey, state);
    await _settings.write(_verifierKey, verifier);

    final uri = Uri.parse(authorizeUrl).replace(queryParameters: {
      'response_type': 'code',
      'client_id': config.clientId,
      'redirect_uri': config.redirectUri,
      'scope': scopes,
      'state': state,
      'code_challenge': Pkce.challenge(verifier),
      'code_challenge_method': 'S256',
    });
    return launchUrl(uri, webOnlyWindowName: '_self');
  }

  /// Tauscht den `code` aus der Rücksprung-Adresse gegen ein Token.
  /// `false`, wenn die Adresse keinen gültigen Rücksprung enthält.
  Future<bool> handleRedirect([Uri? base]) async {
    final config = _config;
    if (config == null) return false;
    final params = (base ?? Uri.base).queryParameters;
    final code = params['code'];
    final state = params['state'];
    if (code == null || state == null) return false;

    final expected = await _settings.read(_stateKey);
    final verifier = await _settings.read(_verifierKey);
    await _settings.write(_stateKey, '');
    await _settings.write(_verifierKey, '');
    if (expected == null || expected != state || verifier == null) return false;

    final response = await _client.post(
      Uri.parse(tokenUrl),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: {
        'grant_type': 'authorization_code',
        'client_id': config.clientId,
        'code': code,
        'redirect_uri': config.redirectUri,
        'code_verifier': verifier,
      },
    ).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) return false;
    final json = jsonDecode(response.body);
    final token = json is Map ? json['access_token'] : null;
    if (token is! String || token.isEmpty) return false;

    _token = token;
    await _settings.write(_tokenKey, token);
    await _fetchUsername();
    notifyListeners();
    return true;
  }

  Future<void> signOut() async {
    final token = _token;
    _token = null;
    await _settings.write(_tokenKey, '');
    await _settings.write(_stateKey, '');
    await _settings.write(_verifierKey, '');
    if (token != null) {
      try {
        await _client.post(
          Uri.parse(revokeUrl),
          headers: {'Content-Type': 'application/x-www-form-urlencoded'},
          body: {'token': token, 'client_id': _config?.clientId ?? ''},
        ).timeout(const Duration(seconds: 10));
      } catch (_) {
        // Widerrufen ist eine Höflichkeit; lokal ist das Token so oder so weg.
      }
    }
    notifyListeners();
  }

  /// Wirft ein Token weg, das der Server nicht mehr akzeptiert (401). Kein
  /// Widerruf nötig – es ist bereits ungültig. Der nächste Versand fragt
  /// wieder nach der Anmeldung, statt stillschweigend anonym zu senden.
  Future<void> invalidate() async {
    if (_token == null) return;
    _token = null;
    await _settings.write(_tokenKey, '');
    notifyListeners();
  }

  Future<void> _fetchUsername() async {
    final token = _token;
    if (token == null) return;
    try {
      final response = await _client.get(
        Uri.parse('$_api/api/0.6/user/details.json'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return;
      final json = jsonDecode(response.body);
      final user = json is Map ? json['user'] : null;
      final name = user is Map ? user['display_name'] : null;
      if (name is String && name.isNotEmpty) {
        _username = name;
        await _settings.write(_usernameKey, name);
      }
    } catch (_) {
      // Ohne Namen bleibt die Anmeldung gültig; er ist nur Anzeige.
    }
  }

  static String? _emptyToNull(String? value) =>
      value == null || value.isEmpty ? null : value;
}
