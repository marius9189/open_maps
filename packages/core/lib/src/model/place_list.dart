import '../ids.dart';
import 'json_value.dart';

/// Benannte Sammlung von Orten.
class PlaceList {
  const PlaceList({
    required this.id,
    required this.name,
    this.sort = 0,
    required this.createdAt,
  });

  final String id;
  final String name;
  final int sort;
  final DateTime createdAt;

  factory PlaceList.create(String name, {int sort = 0}) => PlaceList(
        id: newId(),
        name: name,
        sort: sort,
        createdAt: DateTime.now().toUtc(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'sort': sort,
        'createdAt': createdAt.toIso8601String(),
      };

  static PlaceList? tryFromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final name = json['name'];
    if (id is! String || name is! String) return null;
    return PlaceList(
      id: id,
      name: name,
      sort: intValue(json['sort']) ?? 0,
      createdAt: DateTime.tryParse(stringValue(json['createdAt']) ?? '') ??
          epoch,
    );
  }
}
