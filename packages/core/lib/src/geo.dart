import 'dart:math' as math;

/// Punkt in WGS84.
class GeoPoint {
  const GeoPoint(this.lat, this.lon);

  final double lat;
  final double lon;

  @override
  bool operator ==(Object other) =>
      other is GeoPoint && other.lat == lat && other.lon == lon;

  @override
  int get hashCode => Object.hash(lat, lon);

  @override
  String toString() => '${lat.toStringAsFixed(6)},${lon.toStringAsFixed(6)}';

  Map<String, dynamic> toJson() => {'lat': lat, 'lon': lon};

  static GeoPoint? tryFromJson(Object? json) {
    if (json is! Map) return null;
    final lat = json['lat'];
    final lon = json['lon'];
    if (lat is! num || lon is! num) return null;
    return GeoPoint(lat.toDouble(), lon.toDouble());
  }
}

/// Rechteck in Grad.
class GeoBounds {
  const GeoBounds(this.south, this.west, this.north, this.east);

  final double south;
  final double west;
  final double north;
  final double east;

  /// Ob [p] im Rechteck liegt. Ein Rechteck über den 180. Längengrad
  /// (`west > east`) umschließt beide Ränder, nicht die Mitte.
  bool contains(GeoPoint p) {
    if (p.lat < south || p.lat > north) return false;
    return west <= east
        ? p.lon >= west && p.lon <= east
        : p.lon >= west || p.lon <= east;
  }

  GeoPoint get center => GeoPoint((south + north) / 2, (west + east) / 2);

  @override
  String toString() => '$south,$west,$north,$east';
}

const earthRadiusMeters = 6371008.8;

/// Entfernung in Metern (Haversine).
double distanceMeters(GeoPoint a, GeoPoint b) {
  final dLat = _rad(b.lat - a.lat);
  final dLon = _rad(b.lon - a.lon);
  final lat1 = _rad(a.lat);
  final lat2 = _rad(b.lat);
  final h = math.pow(math.sin(dLat / 2), 2) +
      math.cos(lat1) * math.cos(lat2) * math.pow(math.sin(dLon / 2), 2);
  return 2 * earthRadiusMeters * math.asin(math.min(1, math.sqrt(h)));
}

double _rad(double deg) => deg * math.pi / 180;

/// Rechteck um einen Punkt mit Radius in Metern.
GeoBounds boundsAround(GeoPoint center, double radiusMeters) {
  final dLat = radiusMeters / earthRadiusMeters * 180 / math.pi;
  final dLon = math.min(180.0, dLat / math.max(0.01, math.cos(_rad(center.lat))));
  return GeoBounds(
    math.max(-90.0, center.lat - dLat),
    _wrapLon(center.lon - dLon),
    math.min(90.0, center.lat + dLat),
    _wrapLon(center.lon + dLon),
  );
}

double _wrapLon(double lon) {
  var value = lon;
  while (value < -180) {
    value += 360;
  }
  while (value > 180) {
    value -= 360;
  }
  return value;
}
