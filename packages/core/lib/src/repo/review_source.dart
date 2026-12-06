import '../geo.dart';
import '../model/review.dart';

/// Bewertungen lesen; die App sieht nur diese Schnittstelle.
abstract interface class ReviewSource {
  Future<List<Review>> forSubject(String geoUri);

  /// Für die Kartenebene: alles im sichtbaren Ausschnitt.
  Future<List<Review>> inBounds(GeoBounds bounds);

  /// Zeitpunkt der letzten erfolgreichen Abfrage, für den Offline-Hinweis.
  DateTime? get lastFetchedAt;
}

/// Bewertungen schreiben. Der Mangrove-Adapter signiert den Entwurf auf dem
/// Gerät.
abstract interface class ReviewPublisher {
  Future<void> publish(ReviewDraft draft);
}
