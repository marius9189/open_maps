import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps_core/open_maps_core.dart';

/// Der Export (tools/pois) liest `categories.json`. Driftet die Tabelle in
/// `packages/core` davon weg, fehlen im Bestand stillschweigend Kategorien.
void main() {
  test('categories.json passt zu categoryOsmTags', () {
    final file = File('../../tools/pois/categories.json');
    expect(
      file.existsSync(),
      isTrue,
      reason: 'neu erzeugen: dart run tool/dump_categories.dart > '
          '../../tools/pois/categories.json',
    );
    final fromFile = <String, List<String>>{
      for (final entry in (jsonDecode(file.readAsStringSync()) as Map).entries)
        entry.key as String: List<String>.from(entry.value as List),
    };
    expect(fromFile, categoryOsmTags);
  });
}
