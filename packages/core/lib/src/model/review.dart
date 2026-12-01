import 'json_value.dart';
import 'review_image.dart';

/// Längste Notiz, die diese App schreibt. Es ist zugleich Mangroves Grenze
/// für `opinion`: die Notiz ist derselbe Text, der beim Veröffentlichen dort
/// landet. Deshalb gilt die Grenze überall – im Editor, im Bewertungsfeld und
/// noch einmal als Netz vor dem Signieren – und nicht erst beim Einreichen.
const int maxReviewTextLength = 1000;

/// Eine Bewertung, wie sie angezeigt wird. Neutrales Modell – der Mangrove-
/// Adapter füllt es, das große Projekt kann weitere Quellen anschließen.
class Review {
  const Review({
    required this.id,
    required this.subject,
    required this.rating,
    this.opinion,
    required this.createdAt,
    this.author,
    this.credibility,
    this.images = const [],
    this.license,
    this.origin = 'mangrove',
  });

  final String id;

  /// Geo-URI des bewerteten Subjekts.
  final String subject;

  /// Sterne von 1 bis 5, Zwischenwerte erlaubt: Mangrove rechnet in 101
  /// Stufen von 0 bis 100, das sind 25 Stufen je Stern (`ratingToStars`).
  final double rating;
  final String? opinion;
  final DateTime createdAt;
  final String? author;
  final double? credibility;
  final List<ReviewImage> images;

  /// Lizenz der Bewertung, z. B. `CC-BY-SA-4.0`. Gehört zur Attribution.
  final String? license;

  /// `mangrove` oder `local`.
  final String origin;

  Map<String, dynamic> toJson() => {
        'id': id,
        'subject': subject,
        'rating': rating,
        if (opinion != null) 'opinion': opinion,
        'createdAt': createdAt.toIso8601String(),
        if (author != null) 'author': author,
        if (credibility != null) 'credibility': credibility,
        'images': [for (final image in images) image.toJson()],
        if (license != null) 'license': license,
        'origin': origin,
      };
}
/// Eigene Bewertung als Entwurf: gleiche Felder wie [Review], aber ohne
/// Signatur und ohne Veröffentlichung. Später signiert der Mangrove-Adapter
/// genau dieses Objekt – Inhalte bleiben unverändert.
///
/// [rating] zählt Sterne (1–5), wie in [Review]; die Umrechnung in Mangroves
/// Skala von 0 bis 100 macht `starsToRating` beim Signieren.
class ReviewDraft {
  const ReviewDraft({
    required this.subject,
    required this.rating,
    this.opinion,
    required this.createdAt,
    this.images = const [],
    this.state = 'draft',
  });

  final String subject;
  final int rating;
  final String? opinion;
  final DateTime createdAt;
  final List<ReviewImage> images;
  final String state;

  Map<String, dynamic> toJson() => {
        'subject': subject,
        'rating': rating,
        if (opinion != null) 'opinion': opinion,
        'createdAt': createdAt.toIso8601String(),
        'images': [for (final image in images) image.toJson()],
        'state': state,
      };

  static ReviewDraft? tryFromJson(Object? json) {
    if (json is! Map) return null;
    final subject = json['subject'];
    final rating = json['rating'];
    // Auch die Skala prüfen: eine 0 oder 6 überlebt sonst bis zum Signieren.
    if (subject is! String || rating is! num) return null;
    if (rating < 1 || rating > 5) return null;
    return ReviewDraft(
      subject: subject,
      rating: rating.toInt(),
      opinion: stringValue(json['opinion']),
      createdAt: DateTime.tryParse(stringValue(json['createdAt']) ?? '') ?? epoch,
      images: ReviewImage.listFromJson(json['images']),
      state: stringValue(json['state']) ?? 'draft',
    );
  }
}
