import '../geo.dart';
import '../model/review.dart';

/// Bewertungen lesen. Jetzt Mangrove, später zusätzlich Aggregator-Cache
/// oder ein eigener Node – die App sieht nur diese Schnittstelle.
abstract interface class ReviewSource {
  Future<List<Review>> forSubject(String geoUri);

  /// Für die Kartenebene: alles im sichtbaren Ausschnitt.
  Future<List<Review>> inBounds(GeoBounds bounds);

  /// Zeitpunkt der letzten erfolgreichen Abfrage, für den Offline-Hinweis.
  DateTime? get lastFetchedAt;
}

/// Bewertungen schreiben. In der Vorstufe schreibt der lokale Adapter nur
/// Entwürfe; der Mangrove-Adapter signiert später dasselbe Objekt.
abstract interface class ReviewPublisher {
  Future<void> publish(ReviewDraft draft);
}
