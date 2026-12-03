import 'dart:convert';

import '../storage/settings_store.dart';

/// Wohin und wie synchronisiert wird. Die Zugangsdaten liegen **nur** in der
/// lokalen Ablage – bewusst nicht in `UserSettings` und damit nicht in Export
/// und Import: ein Zugangsmittel gehört nicht in eine Sicherungsdatei.
class SyncConfig {
  const SyncConfig({
    this.url = '',
    this.username = '',
    this.password = '',
    this.includeIdentity = true,
    this.autoSync = false,
  });

  /// Vollständige Adresse **der Datei**, etwa
  /// `https://cloud.example/remote.php/dav/files/me/open_maps/sync.enc`.
  final String url;
  final String username;
  final String password;

  /// Ob die Mangrove-ID mitreist. Aus heißt: sie wird weder gelesen noch
  /// geschrieben; eine auf dem Server liegende ID bleibt unangetastet.
  final bool includeIdentity;

  /// Nach jeder lokalen Änderung (kurz verzögert) synchronisieren.
  final bool autoSync;

  bool get isConfigured =>
      validateUrl(url) == null && username.trim().isNotEmpty && password.isNotEmpty;

  /// Die Sync-Datei heißt immer gleich. Ordner-Adressen werden mit diesem
  /// Namen ergänzt, nachdem die Oberfläche gefragt hat.
  static const defaultFileName = 'sync.enc';

  /// Ob die Adresse auf einen Ordner zeigt statt auf eine Datei: mit
  /// Schrägstrich am Ende, ganz ohne Pfad, oder wenn das letzte Pfadstück keine
  /// Endung hat. Für die Rückfrage reicht das; ein Fehler wäre es nicht.
  static bool looksLikeFolder(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || uri.host.isEmpty) return false;
    final path = uri.path;
    if (path.isEmpty || path.endsWith('/')) return true;
    final last = path.split('/').last;
    return !last.contains('.');
  }

  /// Die Datei-Adresse zu einer Ordner-Adresse. Ohne Schrägstrich dazwischen
  /// bleibt eine bereits vorhandene Datei-Adresse unverändert.
  static String fileUrlFor(
    String raw, {
    String name = defaultFileName,
  }) {
    final text = raw.trim();
    if (!looksLikeFolder(text)) return text;
    return text.endsWith('/') ? '$text$name' : '$text/$name';
  }

  Uri? get uri => Uri.tryParse(url.trim());

  SyncConfig copyWith({
    String? url,
    String? username,
    String? password,
    bool? includeIdentity,
    bool? autoSync,
  }) =>
      SyncConfig(
        url: url ?? this.url,
        username: username ?? this.username,
        password: password ?? this.password,
        includeIdentity: includeIdentity ?? this.includeIdentity,
        autoSync: autoSync ?? this.autoSync,
      );

  Map<String, dynamic> toJson() => {
        'url': url,
        'username': username,
        'password': password,
        'includeIdentity': includeIdentity,
        'autoSync': autoSync,
      };

  static SyncConfig? tryFromJson(Object? json) {
    if (json is! Map) return null;
    final url = json['url'];
    final username = json['username'];
    final password = json['password'];
    if (url is! String || username is! String || password is! String) {
      return null;
    }
    return SyncConfig(
      url: url,
      username: username,
      password: password,
      includeIdentity: json['includeIdentity'] != false,
      autoSync: json['autoSync'] == true,
    );
  }

  /// `null` heißt brauchbar; sonst steht hier, was fehlt. Dieselben Grenzen wie
  /// bei den fremden Diensten: nur TLS, `http` nur für den eigenen Rechner.
  ///
  /// Eine Ordner-Adresse ist erlaubt – die Oberfläche fragt dann, ob die
  /// Sync-Datei darin angelegt werden soll ([fileUrlFor]).
  static String? validateUrl(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return 'Bitte die Adresse der Sync-Datei angeben.';
    final uri = Uri.tryParse(text);
    if (uri == null || uri.host.isEmpty) {
      return 'Bitte eine vollständige Adresse angeben, etwa '
          'https://cloud.example/…/sync.enc.';
    }
    final secure = uri.scheme == 'https';
    final local = uri.host == 'localhost' || uri.host == '127.0.0.1';
    if (!secure && !(uri.scheme == 'http' && local)) {
      return 'Nur https ist erlaubt (http nur für localhost).';
    }
    if (uri.userInfo.isNotEmpty) {
      return 'Zugangsdaten gehören nicht in die Adresse; dafür sind die '
          'Felder darunter da.';
    }
    if (uri.hasQuery || uri.hasFragment) {
      return 'Die Adresse ohne Fragezeichen und Raute angeben.';
    }
    return null;
  }
}

/// Liest und schreibt die Sync-Einstellungen in der lokalen Ablage.
class SyncConfigStore {
  const SyncConfigStore(this._settings);

  static const storageKey = 'sync.config';

  final SettingsStore _settings;

  Future<SyncConfig> load() async {
    final raw = await _settings.read(storageKey);
    if (raw == null || raw.isEmpty) return const SyncConfig();
    try {
      return SyncConfig.tryFromJson(jsonDecode(raw)) ?? const SyncConfig();
    } on FormatException {
      return const SyncConfig();
    }
  }

  Future<void> save(SyncConfig config) =>
      _settings.write(storageKey, jsonEncode(config.toJson()));

  Future<void> clear() => _settings.write(storageKey, '');
}
