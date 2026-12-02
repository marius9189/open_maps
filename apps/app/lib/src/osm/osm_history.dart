import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:open_maps_core/open_maps_core.dart';

import '../config/services.dart';

/// Was die OSM-Historie über einen heutigen POI sagt.
///
/// [closedAt] ist gesetzt, wenn eine frühere Fassung den gesuchten Namen trug
/// und die jüngste Fassung ihn nicht mehr trägt (umbenannt) oder das Objekt
/// gelöscht wurde. Das ist ein Beleg für „nicht mehr vorhanden", keine Aussage
/// darüber, ob der Eintrag falsch war oder der Betrieb aufgegeben hat.
class OsmPlaceHistory {
  const OsmPlaceHistory({this.currentName, this.closedAt});

  final String? currentName;
  final DateTime? closedAt;

  bool get isClosed => closedAt != null;
}

/// Liest die Versionsgeschichte eines OSM-Objekts. Reine Leseabfrage an die
/// öffentliche OSM-API; Konten und Meldungen der App bleiben davon unberührt.
class OsmHistorySource {
  OsmHistorySource({
    http.Client? client,
    Services? services,
    this.timeout = const Duration(seconds: 12),
  })  : _client = client ?? http.Client(),
        services = services ?? Services();

  final http.Client _client;
  final Services services;
  final Duration timeout;

  final Map<String, OsmPlaceHistory?> _cache = {};

  /// Sucht unter `node`, `way` und `relation` nach [id], bis eine Geschichte
  /// den Namen [name] kennt. Die Kennungen der drei Arten sind getrennt; die
  /// erste passende Geschichte gewinnt.
  Future<OsmPlaceHistory?> lookup({
    required String name,
    required int id,
    bool includeWayAndRelation = true,
  }) async {
    final key = '${normalizeSearchText(name)}:$id';
    if (_cache.containsKey(key)) return _cache[key];
    final types = includeWayAndRelation
        ? const ['node', 'way', 'relation']
        : const ['node'];
    for (final type in types) {
      final result = await _lookupType(type, id, name);
      if (result != null) {
        _cache[key] = result;
        return result;
      }
    }
    _cache[key] = null;
    return null;
  }

  Future<OsmPlaceHistory?> _lookupType(
    String type,
    int id,
    String name,
  ) async {
    final response = await _client
        .get(services.osmHistory(type, id), headers: {
          'Accept': 'application/json',
        })
        .timeout(timeout);
    if (response.statusCode != 200) return null;
    final Object? data;
    try {
      data = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      return null;
    }
    if (data is! Map) return null;
    final elements = data['elements'];
    if (elements is! List) return null;
    final versions = elements.whereType<Map>().toList();
    if (versions.isEmpty) return null;

    final wanted = normalizeSearchText(name);
    var lastMatch = -1;
    for (var i = 0; i < versions.length; i++) {
      final tags = versions[i]['tags'];
      if (tags is! Map) continue;
      final versionName = tags['name'];
      if (versionName is String && normalizeSearchText(versionName) == wanted) {
        lastMatch = i;
      }
    }
    if (lastMatch < 0) return null;

    final current = versions.last;
    final currentTags = current['tags'];
    final currentName = currentTags is Map && currentTags['name'] is String
        ? currentTags['name'] as String
        : null;
    if (current['visible'] != false &&
        currentName != null &&
        normalizeSearchText(currentName) == wanted) {
      // Derselbe Name steht noch heute dran.
      return OsmPlaceHistory(currentName: currentName);
    }

    // Der Name verschwand mit der ersten Fassung danach; bei einer Löschung
    // ist das die Löschfassung selbst.
    final after = lastMatch + 1 < versions.length
        ? versions[lastMatch + 1]
        : versions.last;
    final timestamp = DateTime.tryParse(after['timestamp'] as String? ?? '');
    return OsmPlaceHistory(
      currentName: currentName,
      closedAt: (timestamp ?? DateTime.now()).toUtc(),
    );
  }
}
