import 'json_value.dart';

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
    required this.publishedAt,
    this.editedAt,
    this.deletedAt,
  });

  /// Geo-URI, unter der die Bewertung steht.
  final String subject;

  /// Kennung der **ursprünglichen** Bewertung: `urn:maresi:$signature` nennt
  /// sie in jeder späteren Bearbeitung und Löschung.
  final String signature;

  /// Sterne von 1 bis 5, wie in der Oberfläche.
  final int rating;
  final String? opinion;

  final DateTime publishedAt;
  final DateTime? editedAt;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;

  /// Ob [rating] und [opinion] von dieser Fassung abweichen.
  bool differsFrom({required int rating, String? opinion}) =>
      this.rating != rating || (this.opinion ?? '') != (opinion ?? '');

  PublishedReview copyWith({
    int? rating,
    Object? opinion = _unset,
    DateTime? editedAt,
    DateTime? deletedAt,
  }) =>
      PublishedReview(
        subject: subject,
        signature: signature,
        rating: rating ?? this.rating,
        opinion: opinion == _unset ? this.opinion : opinion as String?,
        publishedAt: publishedAt,
        editedAt: editedAt ?? this.editedAt,
        deletedAt: deletedAt ?? this.deletedAt,
      );

  Map<String, dynamic> toJson() => {
        'subject': subject,
        'signature': signature,
        'rating': rating,
        if (opinion != null) 'opinion': opinion,
        'publishedAt': publishedAt.toIso8601String(),
        if (editedAt != null) 'editedAt': editedAt!.toIso8601String(),
        if (deletedAt != null) 'deletedAt': deletedAt!.toIso8601String(),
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
      publishedAt: _date(json['publishedAt']) ?? epoch,
      editedAt: _date(json['editedAt']),
      deletedAt: _date(json['deletedAt']),
    );
  }
}

const _unset = Object();

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toUtc() : null;
