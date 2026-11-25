import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:open_maps_core/open_maps_core.dart';

/// Die Kartenquelle ist Konfiguration: Profil lesen, nicht im Code verdrahten.
Future<ProviderProfile> loadProviderProfile(String assetPath) async {
  final raw = await rootBundle.loadString(assetPath);
  return ProviderProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}
