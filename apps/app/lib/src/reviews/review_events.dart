import 'package:flutter/foundation.dart';

/// Zähler, der bei jedem eigenen Schreiben wächst (veröffentlichen, ändern,
/// löschen). Abschnitte, die Bewertungen anzeigen, hören darauf und holen neu,
/// statt den Stand von vor der Änderung stehen zu lassen.
final reviewRevision = ValueNotifier<int>(0);

/// Meldet, dass eine Bewertung geschrieben wurde.
void reviewWritten() => reviewRevision.value++;

/// Eine Bewertungsquelle, die zwischenspeichert, muss ihren Stand nach einem
/// eigenen Schreiben verwerfen können – sonst zeigt die App minutenlang die
/// Fassung von vorher.
abstract interface class ReviewCacheInvalidator {
  void invalidate(String geoUri);
}
