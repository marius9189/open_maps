import 'package:open_maps_core/open_maps_core.dart';

/// Link in den OSM-Editor für ein bekanntes Objekt.
///
/// iD öffnet an der Position und mit dem Objekt ausgewählt. Ein Konto braucht
/// es erst beim Speichern – der Link selbst ist harmlos und darf deshalb auch
/// anonym angeboten werden.
///
/// `null`, wenn Art oder Kennung fehlen oder nicht zu OSM passen; dann gibt es
/// keinen Knopf, statt eines Ziels, das ins Leere führt.
Uri? osmEditUri({
  required String? type,
  required int? id,
  required GeoPoint point,
  int zoom = 19,
}) {
  final kind = type;
  if (id == null || id <= 0 || kind == null) return null;
  if (kind != 'node' && kind != 'way' && kind != 'relation') return null;
  return Uri.https('www.openstreetmap.org', '/edit', {kind: '$id'}).replace(
    fragment: 'map=$zoom/${point.lat.toStringAsFixed(5)}/'
        '${point.lon.toStringAsFixed(5)}',
  );
}
