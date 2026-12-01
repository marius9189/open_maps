import 'json_value.dart';

/// Ein Bild an einer Bewertung: Adresse plus optionaler Alternativtext.
///
/// [src] ist eine öffentlich erreichbare Adresse oder – solange das Bild nur
/// auf diesem Gerät liegt – ein `data:`-URI. Mangrove nimmt nur Adressen an;
/// beim Veröffentlichen wandert ein lokales Bild deshalb erst zum Dateidienst.
class ReviewImage {
  const ReviewImage({required this.src, this.label});

  /// Mangrove nimmt höchstens fünf Bilder je Bewertung.
  static const maxCount = 5;

  /// Längster Alternativtext, den der Standard erlaubt.
  static const maxLabelLength = 50;

  final String src;
  final String? label;

  /// Ob das Bild noch auf diesem Gerät liegt statt bei einem Dienst.
  bool get isLocal => src.startsWith('data:');

  Map<String, dynamic> toJson() => {
        'src': src,
        if (label != null && label!.isNotEmpty) 'label': label,
      };

  static ReviewImage? tryFromJson(Object? json) {
    // Ältere Fassungen schrieben nur die Adresse als Zeichenkette.
    if (json is String) {
      return json.trim().isEmpty ? null : ReviewImage(src: json);
    }
    if (json is! Map) return null;
    final src = stringValue(json['src']);
    if (src == null || src.trim().isEmpty) return null;
    final label = stringValue(json['label']);
    return ReviewImage(
      src: src,
      label: label == null || label.trim().isEmpty ? null : label.trim(),
    );
  }

  /// Liest eine Liste, überspringt Unbrauchbares und begrenzt auf [maxCount].
  static List<ReviewImage> listFromJson(Object? json) {
    final items = listValue(json);
    if (items == null) return const [];
    final images = <ReviewImage>[];
    for (final item in items) {
      final image = tryFromJson(item);
      if (image == null) continue;
      images.add(image);
      if (images.length == maxCount) break;
    }
    return images;
  }

  @override
  bool operator ==(Object other) =>
      other is ReviewImage && other.src == src && other.label == label;

  @override
  int get hashCode => Object.hash(src, label);
}
