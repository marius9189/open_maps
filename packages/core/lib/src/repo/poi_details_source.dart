import '../geo.dart';
import '../model/poi_details.dart';

/// Zusatzangaben zu einem Ort (Adresse, Öffnungszeiten, Website, Telefon).
/// Die Kartenkacheln tragen sie nicht; sie kommen aus dem OSM-Objekt.
abstract interface class PoiDetailsSource {
  Future<PoiDetails?> forPoi({
    required GeoPoint point,
    String? name,
    String? sourceRef,
  });
}
