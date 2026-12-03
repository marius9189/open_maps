import 'package:open_maps_core/open_maps_core.dart';

/// Das Subjekt einer Mangrove-Bewertung: Punkt, Radius und Name.
///
/// Wo OSM den Ort kennt, kommen Punkt und Name aus dem OSM-Objekt. Nur so
/// treffen ein Kachel-Tap, ein Suchtreffer und ein gemerkter Ort dasselbe
/// `geo:`-Subjekt – vorher trug jeder Weg seinen eigenen Punkt, und dieselbe
/// Stelle bekam mehrere Bewertungspunkte.
class ReviewSubject {
  const ReviewSubject({
    required this.uri,
    required this.name,
    required this.point,
    this.radius = 25,
    this.osmRef,
  });

  /// Das fertige `geo:`-Subjekt.
  final String uri;

  final String name;
  final GeoPoint point;
  final int radius;

  /// Vollständige OSM-Kennung (`osm:node/123`), wenn der Ort dort bekannt ist.
  final String? osmRef;

  bool get isOsm => osmRef != null;

  /// Ein vorhandenes Subjekt übernehmen, etwa das einer bereits
  /// veröffentlichten Bewertung.
  factory ReviewSubject.fromUri(String uri) {
    final geo = GeoUri.tryParse(uri);
    if (geo == null) throw FormatException('Kein geo:-Subjekt: $uri');
    return ReviewSubject(
      uri: uri,
      name: geo.query ?? '',
      point: GeoPoint(geo.lat, geo.lon),
      radius: geo.radius,
    );
  }

  /// Dasselbe Subjekt mit einem anderen Namen – der Punkt bleibt.
  String withName(String name) => GeoUri(
        lat: point.lat,
        lon: point.lon,
        radius: radius,
        query: name,
      ).build();
}

/// Löst das Bewertungssubjekt für einen Ort auf.
///
/// [details] fragt Nominatim: mit vollständiger Kennung per Lookup, sonst über
/// Namen und Punkt. Fehler, Zeitüberschreitung und fehlende Antworten sind
/// kein Grund, das Veröffentlichen zu blockieren – dann bleibt es beim Ort
/// selbst.
Future<ReviewSubject> resolveReviewSubject({
  required PoiDetailsSource? details,
  required GeoPoint point,
  required String name,
  String? sourceRef,
  int radius = 25,
  Duration timeout = const Duration(seconds: 6),
}) async {
  PoiDetails? info;
  if (details != null) {
    try {
      info = await details
          .forPoi(point: point, name: name, sourceRef: sourceRef)
          .timeout(timeout);
    } catch (_) {
      // Ohne Netz oder Antwort bleibt es beim übergebenen Punkt.
    }
  }

  final osmPoint = info?.point;
  final osmRef = info?.osmRef;
  final osmName = info?.name?.trim();
  // Ein anderer Name gehört zu einem anderen Ort: dann nicht dessen Punkt
  // übernehmen. Fehlt der Name im OSM-Objekt, ist der Punkt trotzdem besser
  // als der Kachel-Punkt.
  final nameFits =
      osmName == null || osmName.isEmpty || namesLikelySamePlace(osmName, name);
  final useOsm = osmRef != null && osmPoint != null && nameFits;

  final subjectPoint = useOsm ? osmPoint : point;
  final subjectName =
      useOsm && osmName != null && osmName.isNotEmpty ? osmName : name;

  return ReviewSubject(
    uri: GeoUri(
      lat: subjectPoint.lat,
      lon: subjectPoint.lon,
      radius: radius,
      query: subjectName,
    ).build(),
    name: subjectName,
    point: subjectPoint,
    radius: radius,
    osmRef: useOsm ? osmRef : null,
  );
}
