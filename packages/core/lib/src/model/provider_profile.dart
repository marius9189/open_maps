import 'json_value.dart';

/// Eine Kartenquelle ist Konfiguration, kein Code. Das Profil beschreibt
/// alles, was zum Wechseln nötig ist – später VersaTiles/PMTiles ohne Umbau.
class ProviderProfile {
  const ProviderProfile({
    required this.id,
    required this.label,
    required this.style,
    this.schema = 'openmaptiles',
    required this.attribution,
    this.minZoom = 0,
    this.maxZoom = 20,
    this.capabilities = const {},
    this.tiles,
  });

  final String id;
  final String label;

  /// Style-URL oder Style-JSON (MapLibre nimmt beides).
  final String style;
  final String schema;
  final String attribution;
  final int minZoom;
  final int maxZoom;

  /// z. B. `offline`, `satellite`, `terrain`, `pmtiles`.
  final Set<String> capabilities;

  /// Tile-Template, falls der Style relativ ist.
  final String? tiles;

  bool supports(String capability) => capabilities.contains(capability);

  factory ProviderProfile.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final style = json['style'];
    if (id is! String || style is! String) {
      throw const FormatException('Provider-Profil braucht id und style');
    }
    return ProviderProfile(
      id: id,
      label: stringValue(json['label']) ?? id,
      style: style,
      schema: stringValue(json['schema']) ?? 'openmaptiles',
      attribution: stringValue(json['attribution']) ?? '',
      minZoom: intValue(json['minZoom']) ?? 0,
      maxZoom: intValue(json['maxZoom']) ?? 20,
      capabilities: listValue(json['capabilities'])
              ?.whereType<String>()
              .toSet() ??
          const {},
      tiles: stringValue(json['tiles']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'style': style,
        'schema': schema,
        'attribution': attribution,
        'minZoom': minZoom,
        'maxZoom': maxZoom,
        'capabilities': capabilities.toList()..sort(),
        if (tiles != null) 'tiles': tiles,
      };
}
