import '../geo.dart';

/// Barrierefreiheit eines POI, wie OpenStreetMap sie angibt. Die Anzeige
/// übersetzt den Wert; gespeichert wird nur die Stufe.
enum WheelchairAccess { yes, limited, no }

/// Angaben zu einem POI, die nicht in den Kartenkacheln stehen.
class PoiDetails {
  const PoiDetails({
    this.name,
    this.lat,
    this.lon,
    this.description,
    this.street,
    this.houseNumber,
    this.postcode,
    this.city,
    this.countryCode,
    this.website,
    this.phone,
    this.openingHours,
    this.operator,
    this.wheelchair,
    this.cuisine,
    this.osmType,
    this.osmId,
    this.osmUrl,
  });

  final String? name;

  /// Punkt des OSM-Objekts, sofern bekannt. Die Kachel liefert für dasselbe
  /// Objekt je nach Zoom einen leicht anderen Punkt; das Bewertungssubjekt
  /// braucht den stabilen aus OSM.
  final double? lat;
  final double? lon;

  /// Freitext aus dem OSM-Tag `description` – der einzige kurze Abriss zum
  /// Ort, den OSM selbst mitliefert. Kein Ersatz für einen Wikipedia-Artikel,
  /// steht also unabhängig davon im Info-Block.
  final String? description;
  final String? street;
  final String? houseNumber;
  final String? postcode;
  final String? city;

  /// Zweibuchstaben-Code des Landes aus OSM/Nominatim, z. B. `DE`. Damit
  /// wählt die Wikipedia-Suche die Sprachen des Landes.
  final String? countryCode;
  final String? website;
  final String? phone;
  final String? openingHours;
  final String? operator;
  final WheelchairAccess? wheelchair;
  final String? cuisine;

  /// Art und Kennung des OSM-Objekts, sofern bekannt. Damit lässt sich der
  /// Eintrag im OSM-Editor öffnen und eine Notiz eindeutig darauf beziehen.
  final String? osmType;
  final int? osmId;

  /// Link auf das Objekt bei openstreetmap.org, falls bekannt.
  final String? osmUrl;

  /// `osm:node/123` – nur bei vollständiger Kennung.
  String? get osmRef =>
      osmType != null && osmId != null ? 'osm:$osmType/$osmId' : null;

  /// Punkt des OSM-Objekts, wenn `lat` und `lon` bekannt sind.
  GeoPoint? get point {
    final lat = this.lat;
    final lon = this.lon;
    return lat == null || lon == null ? null : GeoPoint(lat, lon);
  }

  /// „Musterstraße 12, 30159 Hannover"
  String? get addressLine {
    final streetPart = [street, houseNumber]
        .where((part) => part != null && part.trim().isNotEmpty)
        .join(' ');
    final cityPart = [postcode, city]
        .where((part) => part != null && part.trim().isNotEmpty)
        .join(' ');
    final parts = [streetPart, cityPart].where((p) => p.isNotEmpty).toList();
    return parts.isEmpty ? null : parts.join(', ');
  }

  /// Ob der Block überhaupt etwas zeigt. Der Name zählt nicht: er steht schon
  /// in der Kopfzeile des Blatts, ein Block mit ihm allein wäre leer.
  bool get isEmpty =>
      description == null &&
      addressLine == null &&
      website == null &&
      phone == null &&
      openingHours == null &&
      operator == null &&
      wheelchair == null &&
      cuisine == null &&
      osmUrl == null;
}
