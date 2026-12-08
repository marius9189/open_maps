import 'json_value.dart';
import 'review_image.dart';

/// Was von einer eigenen Bewertung bei Mangrove steht.
///
/// Die Bewertung selbst lebt bei Mangrove; hier steht nur, was die App
/// braucht, um sie wiederzufinden, zu ändern oder zu löschen: ihre Kennung
/// (der dritte Teil ihres JWT) und ihr zuletzt eingereichter Inhalt. Bewusst
/// getrennt von der privaten Bewertung am Ort – beide dürfen auseinandergehen,
/// ohne dass eines das andere überschreibt.
class PublishedReview {
  const PublishedReview({
    required this.subject,
    required this.signature,
    required this.rating,
    this.opinion,
    this.images = const [],
    required this.publishedAt,
    this.editedAt,
    this.deletedAt,
    this.identity,
  });

  /// Geo-URI, unter der die Bewertung steht.
  final String subject;

  /// Kennung der **ursprünglichen** Bewertung: `urn:maresi:$signature` nennt
  /// sie in jeder späteren Bearbeitung und Löschung.
  final String signature;

  /// Sterne von 1 bis 5, wie in der Oberfläche.
  final int rating;
  final String? opinion;

  /// Was zuletzt bei Mangrove an Bildern eingereicht wurde.
  final List<ReviewImage> images;

  final DateTime publishedAt;
  final DateTime? editedAt;
  final DateTime? deletedAt;

  /// Fingerprint der ID, die diese Bewertung signiert hat. `null` bei
  /// Einträgen aus der Zeit vor den mehreren IDs; sie gehören zur damals
  /// einzigen ID und werden beim ersten Abgleich nachgetragen.
  final String? identity;

  bool get isDeleted => deletedAt != null;

  /// Ob [rating], [opinion] oder [images] von dieser Fassung abweichen.
  /// Ohne [images] wird nur der Text verglichen.
  bool differsFrom({
    required int rating,
    String? opinion,
    List<ReviewImage>? images,
  }) =>
      this.rating != rating ||
      (this.opinion ?? '') != (opinion ?? '') ||
      (images != null && !_sameImages(this.images, images));

  static bool _sameImages(List<ReviewImage> a, List<ReviewImage> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  PublishedReview copyWith({
    int? rating,
    Object? opinion = _unset,
    List<ReviewImage>? images,
    DateTime? editedAt,
    DateTime? deletedAt,
    Object? identity = _unset,
  }) =>
      PublishedReview(
        subject: subject,
        signature: signature,
        rating: rating ?? this.rating,
        opinion: opinion == _unset ? this.opinion : opinion as String?,
        images: images ?? this.images,
        publishedAt: publishedAt,
        editedAt: editedAt ?? this.editedAt,
        deletedAt: deletedAt ?? this.deletedAt,
        identity: identity == _unset ? this.identity : identity as String?,
      );

  Map<String, dynamic> toJson() => {
        'subject': subject,
        'signature': signature,
        'rating': rating,
        if (opinion != null) 'opinion': opinion,
        if (images.isNotEmpty)
          'images': [for (final image in images) image.toJson()],
        'publishedAt': publishedAt.toIso8601String(),
        if (editedAt != null) 'editedAt': editedAt!.toIso8601String(),
        if (deletedAt != null) 'deletedAt': deletedAt!.toIso8601String(),
        if (identity != null) 'identity': identity,
      };

  static PublishedReview? tryFromJson(Object? json) {
    if (json is! Map) return null;
    final subject = json['subject'];
    final signature = json['signature'];
    final rating = json['rating'];
    if (subject is! String || signature is! String || rating is! num) {
      return null;
    }
    return PublishedReview(
      subject: subject,
      signature: signature,
      rating: rating.toInt(),
      opinion: stringValue(json['opinion']),
      images: ReviewImage.listFromJson(json['images']),
      publishedAt: _date(json['publishedAt']) ?? epoch,
      editedAt: _date(json['editedAt']),
      deletedAt: _date(json['deletedAt']),
      identity: stringValue(json['identity']),
    );
  }
}

const _unset = Object();

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toUtc() : null;
