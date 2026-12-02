/// Eine Adresse, die der Nutzer eingetragen hat, ist so nicht verwendbar.
///
/// Der Fehlercode ist bewusst roh: die Oberfläche übersetzt ihn über `l10n`,
/// damit kein deutscher Satz in der Konfiguration landet.
enum ServiceInputError {
  empty,
  invalid,
  insecure,
  credentials,
  query,
  wikipediaHost,
}

class ServiceInputException implements Exception {
  const ServiceInputException(this.error);

  final ServiceInputError error;

  @override
  String toString() => 'ServiceInputException($error)';
}

/// Welche Zeile der Einstellungen gemeint ist. Eine Quelle kann mehrere
/// Adressen haben (Mangrove, OSM); sie werden gemeinsam geprüft und gesetzt.
enum ServiceSource { map, photon, nominatim, wikipedia, mangrove, osm, overpass }

/// Die selbst eingestellten Adressen – **nur Abweichungen** von der Vorgabe
/// des Baus.
///
/// Die Vorgaben stehen in `Services` (aus `--dart-define`); hier landet nur,
/// was der Nutzer ausdrücklich anders haben will. Dadurch ist Zurücksetzen
/// dasselbe wie Löschen des Feldes, und ein Export trägt keine doppelten
/// Vorgaben mit sich.
class ServiceOverrides {
  const ServiceOverrides({
    this.photonBase,
    this.nominatimBase,
    this.wikipediaHost,
    this.mangroveBase,
    this.mangroveUploadBase,
    this.mangroveFilesBase,
    this.osmWebBase,
    this.osmApiBase,
    this.osmHistoryBase,
    this.overpassEndpoints,
    this.mapStyle,
    this.mapAttribution,
  });

  final String? photonBase;
  final String? nominatimBase;

  /// Hostmuster der Wikipedia, `{lang}` erlaubt, ohne Schema.
  final String? wikipediaHost;

  final String? mangroveBase;
  final String? mangroveUploadBase;
  final String? mangroveFilesBase;

  final String? osmWebBase;
  final String? osmApiBase;
  final String? osmHistoryBase;

  final List<String>? overpassEndpoints;

  /// Kartenstil: Kennung eines Presets oder eine eigene Stil-Adresse.
  final String? mapStyle;

  /// Quellenangabe für einen eigenen Stil, der keine im JSON mitbringt. Sie
  /// steht dann unten links auf der Karte.
  final String? mapAttribution;

  bool get isEmpty =>
      photonBase == null &&
      nominatimBase == null &&
      wikipediaHost == null &&
      mangroveBase == null &&
      mangroveUploadBase == null &&
      mangroveFilesBase == null &&
      osmWebBase == null &&
      osmApiBase == null &&
      osmHistoryBase == null &&
      (overpassEndpoints == null || overpassEndpoints!.isEmpty) &&
      mapStyle == null &&
      mapAttribution == null;

  Map<String, dynamic> toJson() => {
        if (photonBase != null) 'photon': photonBase,
        if (nominatimBase != null) 'nominatim': nominatimBase,
        if (wikipediaHost != null) 'wikipediaHost': wikipediaHost,
        if (mangroveBase != null) 'mangrove': mangroveBase,
        if (mangroveUploadBase != null) 'mangroveUpload': mangroveUploadBase,
        if (mangroveFilesBase != null) 'mangroveFiles': mangroveFilesBase,
        if (osmWebBase != null) 'osmWeb': osmWebBase,
        if (osmApiBase != null) 'osmApi': osmApiBase,
        if (osmHistoryBase != null) 'osmHistory': osmHistoryBase,
        if (overpassEndpoints != null && overpassEndpoints!.isNotEmpty)
          'overpass': overpassEndpoints,
        if (mapStyle != null) 'mapStyle': mapStyle,
        if (mapAttribution != null) 'mapAttribution': mapAttribution,
      };

  /// Liest einen gespeicherten Satz Adressen. Was sich nicht prüfen lässt,
  /// fällt einzeln heraus; ein kaputter Eintrag darf den Start nicht
  /// verhindern.
  static ServiceOverrides? tryFromJson(Object? json) {
    if (json is! Map) return null;

    String? base(Object? value) {
      final raw = value is String ? value : null;
      if (raw == null || raw.isEmpty) return null;
      try {
        return normalizeBaseUrl(raw);
      } on ServiceInputException {
        return null;
      }
    }

    String? host(Object? value) {
      final raw = value is String ? value : null;
      if (raw == null || raw.isEmpty) return null;
      try {
        return normalizeWikipediaHost(raw);
      } on ServiceInputException {
        return null;
      }
    }

    List<String>? overpass(Object? value) {
      if (value is! List) return null;
      final out = <String>[];
      for (final row in value) {
        if (row is! String) continue;
        try {
          out.add(normalizeBaseUrl(row));
        } on ServiceInputException {
          continue;
        }
      }
      return out.isEmpty ? null : out;
    }

    String? mapStyle(Object? value) {
      if (value is! String || value.isEmpty) return null;
      if (!value.startsWith('http')) return value;
      return base(value);
    }

    return ServiceOverrides(
      photonBase: base(json['photon']),
      nominatimBase: base(json['nominatim']),
      wikipediaHost: host(json['wikipediaHost']),
      mangroveBase: base(json['mangrove']),
      mangroveUploadBase: base(json['mangroveUpload']),
      mangroveFilesBase: base(json['mangroveFiles']),
      osmWebBase: base(json['osmWeb']),
      osmApiBase: base(json['osmApi']),
      osmHistoryBase: base(json['osmHistory']),
      overpassEndpoints: overpass(json['overpass']),
      mapStyle: mapStyle(json['mapStyle']),
      mapAttribution: switch (json['mapAttribution']) {
        final String text when text.trim().isNotEmpty => text.trim(),
        _ => null,
      },
    );
  }

  /// Setzt die Adressen einer Quelle auf den Stand aus [next] und lässt alle
  /// anderen Quellen unangetastet.
  ServiceOverrides merge(ServiceSource source, ServiceOverrides next) {
    return switch (source) {
      ServiceSource.photon => _with(photonBase: next.photonBase ?? photonBase),
      ServiceSource.nominatim =>
        _with(nominatimBase: next.nominatimBase ?? nominatimBase),
      ServiceSource.wikipedia =>
        _with(wikipediaHost: next.wikipediaHost ?? wikipediaHost),
      ServiceSource.mangrove => _with(
          mangroveBase: next.mangroveBase ?? mangroveBase,
          mangroveUploadBase: next.mangroveUploadBase ?? mangroveUploadBase,
          mangroveFilesBase: next.mangroveFilesBase ?? mangroveFilesBase,
        ),
      ServiceSource.osm => _with(
          osmWebBase: next.osmWebBase ?? osmWebBase,
          osmApiBase: next.osmApiBase ?? osmApiBase,
          osmHistoryBase: next.osmHistoryBase ?? osmHistoryBase,
        ),
      ServiceSource.overpass => _with(
          overpassEndpoints: next.overpassEndpoints ?? overpassEndpoints,
        ),
      // Beim Kartenstil ist `null` eine Aussage („Vorgabe"), keine Lücke.
      ServiceSource.map => ServiceOverrides(
          photonBase: photonBase,
          nominatimBase: nominatimBase,
          wikipediaHost: wikipediaHost,
          mangroveBase: mangroveBase,
          mangroveUploadBase: mangroveUploadBase,
          mangroveFilesBase: mangroveFilesBase,
          osmWebBase: osmWebBase,
          osmApiBase: osmApiBase,
          osmHistoryBase: osmHistoryBase,
          overpassEndpoints: overpassEndpoints,
          mapStyle: next.mapStyle,
          // Ohne eigenen Stil gibt es auch keine eigene Quellenangabe.
          mapAttribution: next.mapStyle == null ? null : next.mapAttribution,
        ),
    };
  }

  /// Alles einer Quelle auf die Vorgabe zurück: die Felder fallen heraus.
  ServiceOverrides without(ServiceSource source) {
    final dropPhoton = source == ServiceSource.photon;
    final dropNominatim = source == ServiceSource.nominatim;
    final dropWikipedia = source == ServiceSource.wikipedia;
    final dropMangrove = source == ServiceSource.mangrove;
    final dropOsm = source == ServiceSource.osm;
    final dropOverpass = source == ServiceSource.overpass;
    return ServiceOverrides(
      photonBase: dropPhoton ? null : photonBase,
      nominatimBase: dropNominatim ? null : nominatimBase,
      wikipediaHost: dropWikipedia ? null : wikipediaHost,
      mangroveBase: dropMangrove ? null : mangroveBase,
      mangroveUploadBase: dropMangrove ? null : mangroveUploadBase,
      mangroveFilesBase: dropMangrove ? null : mangroveFilesBase,
      osmWebBase: dropOsm ? null : osmWebBase,
      osmApiBase: dropOsm ? null : osmApiBase,
      osmHistoryBase: dropOsm ? null : osmHistoryBase,
      overpassEndpoints: dropOverpass ? null : overpassEndpoints,
      mapStyle: source == ServiceSource.map ? null : mapStyle,
      mapAttribution: source == ServiceSource.map ? null : mapAttribution,
    );
  }

  /// Kopie mit einzelnen Ersetzungen; was nicht genannt ist, bleibt.
  ServiceOverrides _with({
    String? photonBase,
    String? nominatimBase,
    String? wikipediaHost,
    String? mangroveBase,
    String? mangroveUploadBase,
    String? mangroveFilesBase,
    String? osmWebBase,
    String? osmApiBase,
    String? osmHistoryBase,
    List<String>? overpassEndpoints,
    String? mapStyle,
    String? mapAttribution,
  }) {
    return ServiceOverrides(
      photonBase: photonBase ?? this.photonBase,
      nominatimBase: nominatimBase ?? this.nominatimBase,
      wikipediaHost: wikipediaHost ?? this.wikipediaHost,
      mangroveBase: mangroveBase ?? this.mangroveBase,
      mangroveUploadBase: mangroveUploadBase ?? this.mangroveUploadBase,
      mangroveFilesBase: mangroveFilesBase ?? this.mangroveFilesBase,
      osmWebBase: osmWebBase ?? this.osmWebBase,
      osmApiBase: osmApiBase ?? this.osmApiBase,
      osmHistoryBase: osmHistoryBase ?? this.osmHistoryBase,
      overpassEndpoints: overpassEndpoints ?? this.overpassEndpoints,
      mapStyle: mapStyle ?? this.mapStyle,
      mapAttribution: mapAttribution ?? this.mapAttribution,
    );
  }
}

/// Adresse einer Quelle: `https`, ohne Zugangsdaten, ohne Abfrage – und `http`
/// nur für den eigenen Rechner.
String normalizeBaseUrl(String raw) {
  final text = raw.trim();
  if (text.isEmpty) throw const ServiceInputException(ServiceInputError.empty);
  if (text.contains(RegExp(r'\s'))) {
    throw const ServiceInputException(ServiceInputError.invalid);
  }
  final uri = Uri.tryParse(text);
  if (uri == null || !uri.hasAuthority || uri.host.isEmpty) {
    throw const ServiceInputException(ServiceInputError.invalid);
  }
  if (uri.userInfo.isNotEmpty) {
    throw const ServiceInputException(ServiceInputError.credentials);
  }
  if (uri.hasQuery || uri.hasFragment) {
    throw const ServiceInputException(ServiceInputError.query);
  }
  if (uri.scheme == 'http') {
    if (!_isLoopback(uri.host)) {
      throw const ServiceInputException(ServiceInputError.insecure);
    }
  } else if (uri.scheme != 'https') {
    throw const ServiceInputException(ServiceInputError.invalid);
  }

  // Ein Schrägstrich am Ende ist Geschmack; die App hängt ihre Pfade selbst an.
  var path = uri.path;
  while (path.endsWith('/')) {
    path = path.substring(0, path.length - 1);
  }
  return uri.replace(path: path).toString();
}

/// Hostmuster der Wikipedia: nur Host, `{lang}` erlaubt, kein Schema, kein
/// Pfad.
String normalizeWikipediaHost(String raw) {
  final text = raw.trim();
  if (text.isEmpty) throw const ServiceInputException(ServiceInputError.empty);
  if (text.contains('://') ||
      text.contains('/') ||
      text.contains('@') ||
      text.contains(' ')) {
    throw const ServiceInputException(ServiceInputError.wikipediaHost);
  }
  final host = text.replaceAll('{lang}', 'lang');
  if (!RegExp(r'^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*$').hasMatch(host)) {
    throw const ServiceInputException(ServiceInputError.wikipediaHost);
  }
  return text;
}

/// Overpass: eine Adresse je Zeile. Kommas trennen ebenfalls, damit eine
/// eingefügte Liste aus der README nicht erst umgeschrieben werden muss.
List<String> normalizeOverpassList(String raw) {
  final out = <String>[];
  for (final part in raw.split(RegExp(r'[\r\n,]+'))) {
    final text = part.trim();
    if (text.isEmpty) continue;
    final normalized = normalizeBaseUrl(text);
    if (!out.contains(normalized)) out.add(normalized);
  }
  if (out.isEmpty) throw const ServiceInputException(ServiceInputError.empty);
  return out;
}

bool _isLoopback(String host) {
  final name = host.toLowerCase();
  return name == 'localhost' ||
      name == '127.0.0.1' ||
      name == '::1' ||
      name == '[::1]';
}
