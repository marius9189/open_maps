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
  final int rating;
  final String? opinion;
  final DateTime createdAt;
  final String? author;
  final double? credibility;
  final List<String> images;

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
        'images': images,
        if (license != null) 'license': license,
        'origin': origin,
      };
}
/// Eigene Bewertung als Entwurf: gleiche Felder wie [Review], aber ohne
/// Signatur und ohne Veröffentlichung. Später signiert der Mangrove-Adapter
/// genau dieses Objekt – Inhalte bleiben unverändert.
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
  final List<String> images;
  final String state;

  Map<String, dynamic> toJson() => {
        'subject': subject,
        'rating': rating,
        if (opinion != null) 'opinion': opinion,
        'createdAt': createdAt.toIso8601String(),
        'images': images,
        'state': state,
      };

  static ReviewDraft? tryFromJson(Object? json) {
    if (json is! Map) return null;
    final subject = json['subject'];
    final rating = json['rating'];
    if (subject is! String || rating is! num) return null;
    return ReviewDraft(
      subject: subject,
      rating: rating.toInt(),
      opinion: json['opinion'] as String?,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now().toUtc(),
      images: (json['images'] as List?)?.whereType<String>().toList() ?? const [],
      state: json['state'] as String? ?? 'draft',
    );
  }
}
