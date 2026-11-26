/// Zusammengefasste Bewertung eines Ortes, wie sie in Listen erscheint.
class ReviewSummary {
  const ReviewSummary({required this.average, required this.count});

  /// Durchschnitt von 0 bis 5.
  final double average;
  final int count;

  bool get isEmpty => count == 0;
}
