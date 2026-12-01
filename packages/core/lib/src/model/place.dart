import '../geouri.dart';
import '../ids.dart';
import 'category.dart';
import 'json_value.dart';
import 'review_image.dart';

/// Woher ein gemerkter Ort stammt. Nur Herkunft, nie Identität.
enum PlaceSource { self, osm, photon, import }

PlaceSource placeSourceFromName(String? name) => PlaceSource.values.firstWhere(
      (s) => s.name == name,
      orElse: () => PlaceSource.self,
    );

/// Ein gemerkter Ort. Es gibt keinen Unterschied zwischen „eigener Ort" und
/// „gemerkter POI" – nur `source` und `sourceRef` unterscheiden die Herkunft.
class Place {
  const Place({
    required this.id,
    required this.lat,
    required this.lon,
    required this.name,
    this.categoryId = 'other',
    this.note,
    this.myRating,
    this.images = const [],
    this.tags = const [],
    this.listId,
    this.visited = false,
    this.source = PlaceSource.self,
    this.sourceRef,
    this.hiddenOnMap = false,
    this.visibility = 'private',
    this.address,
    this.website,
    this.phone,
    this.openingHours,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final double lat;
  final double lon;
  final String name;
  final String categoryId;
  final String? note;

  /// Eigener Stern, 1–5. Privat, nie Teil eines öffentlichen Aggregats.
  final int? myRating;

  /// Bilder der privaten Bewertung. `data:`-URIs, solange sie nur hier liegen;
  /// aus einer Mangrove-Bewertung übernommene Bilder behalten ihre Adresse.
  final List<ReviewImage> images;
  final List<String> tags;
  final String? listId;
  final bool visited;
  final PlaceSource source;

  /// z. B. `osm:node/123` oder `photon:...`. Nur Provenienz.
  final String? sourceRef;

  /// Nicht auf der Karte und nicht in der Suche. Der Ort bleibt in „Meine
  /// Orte" und in der Meldungsliste; dort lässt er sich wieder einblenden.
  /// Gedacht für gemeldete Orte, die als Vorschlag auf der Karte stören.
  final bool hiddenOnMap;

  /// In der Vorstufe immer `private`; die Spalte existiert für Plan 1.
  final String visibility;

  /// Was der Nutzer selbst über den Ort weiß: Adresse, Website, Telefon und
  /// Öffnungszeiten. Freiwillig und **nicht** aus OSM – im Editor stehen sie
  /// neben Name und Notiz, und eine Meldung an OSM nimmt sie als Vorschlag mit.
  final String? address;
  final String? website;
  final String? phone;
  final String? openingHours;

  /// Diese Angaben in den Namen, die eine OSM-Meldung benutzt.
  Map<String, String> get osmAttributes => {
        if (address != null) 'addr': address!,
        if (website != null) 'website': website!,
        if (phone != null) 'phone': phone!,
        if (openingHours != null) 'opening_hours': openingHours!,
      };

  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;

  /// Subjekt für Mangrove: Punkt, Radius, Name.
  GeoUri get geo => GeoUri(lat: lat, lon: lon, radius: 25, query: name);

  PlaceCategory? get category => categoryById(categoryId);

  Place copyWith({
    String? name,
    String? categoryId,
    Object? note = _unset,
    Object? myRating = _unset,
    List<ReviewImage>? images,
    List<String>? tags,
    Object? listId = _unset,
    bool? visited,
    Object? sourceRef = _unset,
    bool? hiddenOnMap,
    Object? address = _unset,
    Object? website = _unset,
    Object? phone = _unset,
    Object? openingHours = _unset,
    DateTime? updatedAt,
    Object? deletedAt = _unset,
  }) {
    return Place(
      id: id,
      lat: lat,
      lon: lon,
      name: name ?? this.name,
      categoryId: categoryId ?? this.categoryId,
      note: note == _unset ? this.note : note as String?,
      myRating: myRating == _unset ? this.myRating : myRating as int?,
      images: images ?? this.images,
      tags: tags ?? this.tags,
      listId: listId == _unset ? this.listId : listId as String?,
      visited: visited ?? this.visited,
      source: source,
      sourceRef: sourceRef == _unset ? this.sourceRef : sourceRef as String?,
      hiddenOnMap: hiddenOnMap ?? this.hiddenOnMap,
      visibility: visibility,
      address: address == _unset ? this.address : address as String?,
      website: website == _unset ? this.website : website as String?,
      phone: phone == _unset ? this.phone : phone as String?,
      openingHours: openingHours == _unset
          ? this.openingHours
          : openingHours as String?,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now().toUtc(),
      deletedAt: deletedAt == _unset ? this.deletedAt : deletedAt as DateTime?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'lat': lat,
        'lon': lon,
        'name': name,
        'category': categoryId,
        if (note != null) 'note': note,
        if (myRating != null) 'myRating': myRating,
        if (images.isNotEmpty)
          'images': [for (final image in images) image.toJson()],
        'tags': tags,
        if (listId != null) 'listId': listId,
        'visited': visited,
        'source': source.name,
        if (sourceRef != null) 'sourceRef': sourceRef,
        if (hiddenOnMap) 'hiddenOnMap': true,
        'visibility': visibility,
        if (address != null) 'address': address,
        if (website != null) 'website': website,
        if (phone != null) 'phone': phone,
        if (openingHours != null) 'openingHours': openingHours,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        if (deletedAt != null) 'deletedAt': deletedAt!.toIso8601String(),
      };

  static Place? tryFromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final name = json['name'];
    final lat = json['lat'];
    final lon = json['lon'];
    if (id is! String || name is! String || lat is! num || lon is! num) {
      return null;
    }
    return Place(
      id: id,
      lat: lat.toDouble(),
      lon: lon.toDouble(),
      name: name,
      categoryId: stringValue(json['category']) ?? 'other',
      note: stringValue(json['note']),
      myRating: intValue(json['myRating']),
      images: ReviewImage.listFromJson(json['images']),
      tags: listValue(json['tags'])?.whereType<String>().toList() ?? const [],
      listId: stringValue(json['listId']),
      visited: boolValue(json['visited']) ?? false,
      source: placeSourceFromName(stringValue(json['source'])),
      sourceRef: stringValue(json['sourceRef']),
      hiddenOnMap: boolValue(json['hiddenOnMap']) ?? false,
      visibility: stringValue(json['visibility']) ?? 'private',
      address: stringValue(json['address']),
      website: stringValue(json['website']),
      phone: stringValue(json['phone']),
      openingHours: stringValue(json['openingHours']),
      createdAt: _date(json['createdAt']) ?? epoch,
      updatedAt: _date(json['updatedAt']) ?? epoch,
      deletedAt: _date(json['deletedAt']),
    );
  }

  /// Neuer Ort aus einer Suche oder einem POI-Tap.
  factory Place.create({
    required double lat,
    required double lon,
    required String name,
    String categoryId = 'other',
    PlaceSource source = PlaceSource.self,
    String? sourceRef,
  }) {
    final now = DateTime.now().toUtc();
    return Place(
      id: newId(now: now),
      lat: lat,
      lon: lon,
      name: name,
      categoryId: categoryId,
      source: source,
      sourceRef: sourceRef,
      createdAt: now,
      updatedAt: now,
    );
  }
}

const _unset = Object();

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;
