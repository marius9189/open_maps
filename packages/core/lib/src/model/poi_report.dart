import '../geo.dart';
import '../ids.dart';
import 'json_value.dart';

/// Was an einem POI gemeldet wird. Die Werte sind auch die Feldnamen, die eine
/// spätere `place_edits`-Zeile im kanonischen Bestand erwartet.
enum PoiReportKind {
  closed,
  moved,
  hours,
  name,
  address,
  duplicate,
  other,
  newPlace,
}

PoiReportKind poiReportKindFromName(String? name) =>
    PoiReportKind.values.firstWhere(
      (kind) => kind.name == name,
      orElse: () => PoiReportKind.other,
    );

/// `draft` entsteht vor dem Absenden (und vor einem OSM-Login), `sent` ist bei
/// OSM angekommen, `resolved` hat dort jemand geschlossen, `failed` ist nicht
/// rausgegangen und wartet auf einen erneuten Versuch.
enum PoiReportState { draft, sent, resolved, failed }

PoiReportState poiReportStateFromName(String? name) =>
    PoiReportState.values.firstWhere(
      (state) => state.name == name,
      orElse: () => PoiReportState.draft,
    );

/// Eine Meldung an OpenStreetMap. Die App hält sie als Journal: was gesendet
/// wurde, unter welcher Notiz es steht und wie es dort ergangen ist.
///
/// Die Notiz selbst ist kanonisch bei OSM und lässt sich nicht zurücknehmen;
/// dieser Datensatz ist die lokale Spur davon. Er enthält den Text so, wie er
/// gesendet wurde – sonst ließe sich ein fehlgeschlagener Versuch nicht
/// wiederholen.
class PoiReport {
  const PoiReport({
    required this.id,
    required this.kind,
    required this.title,
    required this.point,
    required this.createdAt,
    required this.updatedAt,
    this.categoryId,
    this.osmRef,
    this.placeId,
    this.newValue,
    this.attributes,
    this.message,
    this.text = '',
    this.noteId,
    this.noteUrl,
    this.state = PoiReportState.draft,
    this.sentAt,
    this.closedAt,
    this.lastCheckedAt,
    this.lastComment,
  });

  final String id;
  final PoiReportKind kind;

  /// Name des Ortes, wie er in der Liste steht.
  final String title;
  final GeoPoint point;

  /// Kategorie des Ortes; für eine Neuanlage die einzige Stelle, an der sie
  /// mitgeht.
  final String? categoryId;

  /// z. B. `osm:node/123`. Fehlt bei einer Neuanlage.
  final String? osmRef;

  /// Der eigene Ort, aus dem die Meldung entstand – für das Ausblenden.
  final String? placeId;

  /// Neuer Wert des betroffenen Feldes (Name, Adresse, Öffnungszeiten).
  final String? newValue;

  /// Weitere Angaben zu einer Neuanlage, nach OSM-Schlüsseln: `addr`,
  /// `website`, `phone`, `opening_hours`. Nur gesetzt, was jemand ausgefüllt
  /// hat; die Notiz zeigt sie als eigene Zeilen.
  final Map<String, String>? attributes;

  /// Freitext des Meldenden.
  final String? message;

  /// Der gesendete Notiztext. Leer, solange nichts gesendet wurde.
  final String text;

  final int? noteId;
  final String? noteUrl;
  final PoiReportState state;
  final DateTime? sentAt;
  final DateTime? closedAt;
  final DateTime? lastCheckedAt;

  /// Letzter Kommentar aus der OSM-Notiz – die Rückfrage eines Mappers.
  final String? lastComment;

  final DateTime createdAt;
  final DateTime updatedAt;

  /// Das Feld, das diese Meldung ändert; `null` bei Schließung, Dublette,
  /// Freitext und Neuanlage.
  String? get field => switch (kind) {
        PoiReportKind.hours => 'opening_hours',
        PoiReportKind.name => 'name',
        PoiReportKind.address => 'addr',
        PoiReportKind.moved => 'position',
        _ => null,
      };

  bool get isOpen =>
      state == PoiReportState.sent ||
      state == PoiReportState.draft ||
      state == PoiReportState.failed;

  PoiReport copyWith({
    String? id,
    String? title,
    String? newValue,
    Map<String, String>? attributes,
    String? message,
    String? text,
    Object? noteId = _unset,
    Object? noteUrl = _unset,
    PoiReportState? state,
    Object? sentAt = _unset,
    Object? closedAt = _unset,
    Object? lastCheckedAt = _unset,
    Object? lastComment = _unset,
    DateTime? updatedAt,
  }) {
    return PoiReport(
      id: id ?? this.id,
      kind: kind,
      title: title ?? this.title,
      point: point,
      categoryId: categoryId,
      osmRef: osmRef,
      placeId: placeId,
      newValue: newValue ?? this.newValue,
      attributes: attributes ?? this.attributes,
      message: message ?? this.message,
      text: text ?? this.text,
      noteId: noteId == _unset ? this.noteId : noteId as int?,
      noteUrl: noteUrl == _unset ? this.noteUrl : noteUrl as String?,
      state: state ?? this.state,
      sentAt: sentAt == _unset ? this.sentAt : sentAt as DateTime?,
      closedAt: closedAt == _unset ? this.closedAt : closedAt as DateTime?,
      lastCheckedAt: lastCheckedAt == _unset
          ? this.lastCheckedAt
          : lastCheckedAt as DateTime?,
      lastComment:
          lastComment == _unset ? this.lastComment : lastComment as String?,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now().toUtc(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'title': title,
        'lat': point.lat,
        'lon': point.lon,
        if (categoryId != null) 'category': categoryId,
        if (osmRef != null) 'osmRef': osmRef,
        if (placeId != null) 'placeId': placeId,
        if (newValue != null) 'newValue': newValue,
        if (attributes != null && attributes!.isNotEmpty)
          'attributes': attributes,
        if (message != null) 'message': message,
        if (text.isNotEmpty) 'text': text,
        if (noteId != null) 'noteId': noteId,
        if (noteUrl != null) 'noteUrl': noteUrl,
        'state': state.name,
        if (sentAt != null) 'sentAt': sentAt!.toIso8601String(),
        if (closedAt != null) 'closedAt': closedAt!.toIso8601String(),
        if (lastCheckedAt != null)
          'lastCheckedAt': lastCheckedAt!.toIso8601String(),
        if (lastComment != null) 'lastComment': lastComment,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  /// Unlesbare Zeilen ergeben `null`; der übrige Bestand bleibt brauchbar.
  static PoiReport? tryFromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final title = json['title'];
    final lat = json['lat'];
    final lon = json['lon'];
    if (id is! String || title is! String || lat is! num || lon is! num) {
      return null;
    }
    return PoiReport(
      id: id,
      kind: poiReportKindFromName(stringValue(json['kind'])),
      title: title,
      point: GeoPoint(lat.toDouble(), lon.toDouble()),
      categoryId: stringValue(json['category']),
      osmRef: stringValue(json['osmRef']),
      placeId: stringValue(json['placeId']),
      newValue: stringValue(json['newValue']),
      attributes: _stringMap(json['attributes']),
      message: stringValue(json['message']),
      text: stringValue(json['text']) ?? '',
      noteId: intValue(json['noteId']),
      noteUrl: stringValue(json['noteUrl']),
      state: poiReportStateFromName(stringValue(json['state'])),
      sentAt: _date(json['sentAt']),
      closedAt: _date(json['closedAt']),
      lastCheckedAt: _date(json['lastCheckedAt']),
      lastComment: stringValue(json['lastComment']),
      createdAt: _date(json['createdAt']) ?? epoch,
      updatedAt: _date(json['updatedAt']) ?? epoch,
    );
  }

  factory PoiReport.create({
    required PoiReportKind kind,
    required String title,
    required GeoPoint point,
    String? categoryId,
    String? osmRef,
    String? placeId,
    String? newValue,
    Map<String, String>? attributes,
    String? message,
  }) {
    final now = DateTime.now().toUtc();
    return PoiReport(
      id: newId(now: now),
      kind: kind,
      title: title,
      point: point,
      categoryId: categoryId,
      osmRef: osmRef,
      placeId: placeId,
      newValue: newValue,
      attributes: attributes,
      message: message,
      createdAt: now,
      updatedAt: now,
    );
  }
}

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toUtc() : null;

Map<String, String>? _stringMap(Object? value) {
  final map = mapValue(value);
  if (map == null) return null;
  final out = <String, String>{};
  for (final entry in map.entries) {
    final key = entry.key;
    final text = entry.value;
    if (key is String && text is String && text.trim().isNotEmpty) {
      out[key] = text;
    }
  }
  return out.isEmpty ? null : out;
}

/// „nicht übergeben" in `copyWith`; `null` heißt dort ausdrücklich „leeren".
const _unset = Object();
