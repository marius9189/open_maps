/// Kennung eines OSM-Objekts, wie die App sie an Meldungen und Links hängt:
/// `osm:node/123`, `osm:way/123` oder `osm:relation/123`.
///
/// Die Kartenkacheln liefern nur `osm_id` (eine Zahl); daraus entsteht
/// `osm:123`. Das ist **keine** vollständige Kennung und darf nicht als
/// OSM-Objekt behandelt werden – sonst fehlt der Typ und der Lookup geht
/// schief.
final _completeOsmRef = RegExp(r'^osm:(node|way|relation)/\d+$');

/// Ob [value] ein vollständiges OSM-Objekt benennt.
bool isCompleteOsmRef(String? value) =>
    value != null && _completeOsmRef.hasMatch(value);

/// Zerlegt eine vollständige Kennung in Typ und Zahl. Unvollständige oder
/// fremde Werte ergeben `null`.
({String type, int id})? parseOsmRef(String? value) {
  if (!isCompleteOsmRef(value)) return null;
  final match = _completeOsmRef.firstMatch(value!)!;
  final id = int.tryParse(value.substring(value.lastIndexOf('/') + 1));
  if (id == null) return null;
  return (type: match.group(1)!, id: id);
}
