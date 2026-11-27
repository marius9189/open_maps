import '../ids.dart';
import 'json_value.dart';

/// Benannte Sammlung von Orten.
class PlaceList {
  const PlaceList({
    required this.id,
    required this.name,
    this.sort = 0,
    required this.createdAt,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? createdAt;

  final String id;
  final String name;
  final int sort;
  final DateTime createdAt;

  /// Für den Abgleich: nur eine jüngere Fassung darf eine ältere ersetzen.
  /// Alte Ablagen kennen das Feld nicht; dort steht das Anlagedatum.
  final DateTime updatedAt;

  factory PlaceList.create(String name, {int sort = 0}) {
    final now = DateTime.now().toUtc();
    return PlaceList(
        id: newId(now: now), name: name, sort: sort, createdAt: now);
  }

  PlaceList copyWith({String? name, int? sort, DateTime? updatedAt}) =>
      PlaceList(
        id: id,
        name: name ?? this.name,
        sort: sort ?? this.sort,
        createdAt: createdAt,
        updatedAt: updatedAt ?? DateTime.now().toUtc(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'sort': sort,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  static PlaceList? tryFromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final name = json['name'];
    if (id is! String || name is! String) return null;
    final createdAt =
        DateTime.tryParse(stringValue(json['createdAt']) ?? '') ?? epoch;
    return PlaceList(
      id: id,
      name: name,
      sort: intValue(json['sort']) ?? 0,
      createdAt: createdAt,
      updatedAt:
          DateTime.tryParse(stringValue(json['updatedAt']) ?? '') ?? createdAt,
    );
  }
}
