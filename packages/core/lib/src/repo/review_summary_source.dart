import '../model/review_summary.dart';

/// Kurzfassung statt aller Bewertungen – eine Anfrage pro Ort, für Listen
/// und Kartenpins.
abstract interface class ReviewSummarySource {
  Future<ReviewSummary?> forSubject(String geoUri);
}
