import 'package:open_maps_core/open_maps_core.dart';

/// Der Eintrag „Eigene Adresse …" im Kartenstil-Menü. Kein Preset, sondern der
/// Weg in den Dialog; als gespeicherter Wert steht dort die URL selbst.
const customMapStyleId = 'custom';

/// Ein fertiger Kartenstil desselben Anbieters. Die Quellenangabe kommt aus
/// dem Stil selbst (MapLibre zeigt sie hinter dem Attributionsknopf).
class MapStylePreset {
  const MapStylePreset({
    required this.id,
    required this.label,
    required this.style,
  });

  final String id;
  final String label;
  final String style;
}

/// Die Kartenstile, die ohne Tippen erreichbar sind.
///
/// Es sind die Standardstile von OpenFreeMap: derselbe Kachel-Dienst, nur
/// unterschiedlich gestaltet. Der erste Eintrag ist das mitgelieferte Profil
/// (aus `assets/providers/openfreemap.json`), damit „Standard" und „das, was
/// im Asset steht" nie auseinanderlaufen.
abstract final class MapStyles {
  static const _tiles = 'https://tiles.openfreemap.org/styles';

  static List<MapStylePreset> presets(ProviderProfile bundled) => [
        MapStylePreset(
          id: bundled.id,
          label: bundled.label,
          style: bundled.style,
        ),
        for (final preset in _known)
          if (preset.id != bundled.id) preset,
      ];

  static const _known = [
    MapStylePreset(
      id: 'openfreemap-bright',
      label: 'OpenFreeMap Bright',
      style: '$_tiles/bright',
    ),
    MapStylePreset(
      id: 'openfreemap-positron',
      label: 'OpenFreeMap Positron',
      style: '$_tiles/positron',
    ),
    MapStylePreset(
      id: 'openfreemap-dark',
      label: 'OpenFreeMap Dark',
      style: '$_tiles/dark',
    ),
    MapStylePreset(
      id: 'openfreemap-fiord',
      label: 'OpenFreeMap Fiord',
      style: '$_tiles/fiord',
    ),
    MapStylePreset(
      id: 'openfreemap-3d',
      label: 'OpenFreeMap 3D',
      style: '$_tiles/3d',
    ),
  ];

  /// Der gespeicherte Wert ist entweder ein Preset-Kennzeichen, eine eigene
  /// Stil-Adresse oder gar nichts (= Vorgabe).
  ///
  /// [missingAttribution] füllt die Lücke, wenn ein eigener Stil keine
  /// Quellenangabe im JSON hat: Nutzende tragen sie dann selbst ein, und sie
  /// erscheint unten links.
  static ProviderProfile profileFor(
    ProviderProfile bundled,
    String? stored, {
    String missingAttribution = '',
  }) {
    if (stored == null || stored.isEmpty) return bundled;
    if (stored.startsWith('http')) {
      return ProviderProfile(
        id: customMapStyleId,
        label: 'Eigene Adresse',
        style: stored,
        attribution: missingAttribution.trim(),
      );
    }
    for (final preset in presets(bundled)) {
      if (preset.id == stored) {
        if (preset.id == bundled.id) return bundled;
        return ProviderProfile(
          id: preset.id,
          label: preset.label,
          style: preset.style,
          attribution: bundled.attribution,
          capabilities: bundled.capabilities,
        );
      }
    }
    return bundled;
  }

  /// Welcher Eintrag im Menü gerade ausgewählt ist.
  static String selectedId(ProviderProfile bundled, String? stored) {
    if (stored == null || stored.isEmpty) return bundled.id;
    if (stored.startsWith('http')) return customMapStyleId;
    for (final preset in presets(bundled)) {
      if (preset.id == stored) return preset.id;
    }
    return bundled.id;
  }

  /// Der Wert, der in den Einstellungen landet: die Vorgabe selbst speichert
  /// niemand.
  static String? storedValue(ProviderProfile bundled, String id) {
    if (id == bundled.id) return null;
    return id;
  }
}
