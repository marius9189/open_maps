// Druckt die Tag-Tabelle aus packages/core als JSON. So nutzen Export
// (tools/pois/build_pois.py) und App dieselbe Quelle.
//
//   dart run tool/dump_categories.dart > ../../tools/pois/categories.json
import 'dart:convert';
import 'dart:io';

import 'package:open_maps_core/open_maps_core.dart';

void main() {
  stdout.write('${const JsonEncoder.withIndent('  ').convert(categoryOsmTags)}\n');
}
