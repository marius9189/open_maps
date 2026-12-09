import 'package:open_maps_core/open_maps_core.dart';

/// Schlüssel der automatischen Ordner in „Meine Orte". Eigene Ordner tragen
/// ihre Listen-ID.
const savedFolderKey = 'saved';
const visitedFolderKey = 'visited';
const publishedFolderKey = 'published';
const privateFolderKey = 'private';

/// Feste Farben der automatischen Ordner; eigene Ordner bekommen ihre Farbe
/// aus [_listColors] nach `PlaceList.sort`.
const _autoColors = <String, int>{
  savedFolderKey: 0xFF64748B,
  visitedFolderKey: 0xFF16A34A,
  publishedFolderKey: 0xFF7C3AED,
  privateFolderKey: 0xFFD97706,
};

const _listColors = <int>[
  0xFFDB2777,
  0xFF0891B2,
  0xFFCA8A04,
  0xFF9333EA,
  0xFFDC2626,
  0xFF0D9488,
];

/// Die Farbe eines Ordners als ARGB-Wert für Flutter. [sort] ist der
/// Sortierwert einer eigenen Liste; er hält die Farbe beim Anlegen weiterer
/// Ordner stabil.
int folderColorValue(String key, {int sort = 1}) {
  final auto = _autoColors[key];
  if (auto != null) return auto;
  final index = (sort - 1) % _listColors.length;
  return _listColors[index < 0 ? 0 : index];
}

/// Dieselbe Farbe als Hex-String für die Kartenexpression.
String folderColorHex(String key, {int sort = 1}) {
  final rgb = folderColorValue(key, sort: sort) & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0')}';
}

/// Der erste eingeschaltete Ordner, zu dem [place] gehört – in fester
/// Reihenfolge, weil sich die automatischen Ordner überschneiden können:
/// eigener Ordner, Gespeichert, Private Bewertungen, Veröffentlicht, Besucht.
String? folderKeyForPlace(
  Place place,
  Set<String> enabled, {
  required bool isPublished,
}) {
  if (enabled.isEmpty) return null;
  final listId = place.listId;
  if (listId != null) {
    if (enabled.contains(listId)) return listId;
  } else if (enabled.contains(savedFolderKey)) {
    return savedFolderKey;
  }
  if (place.myRating != null && !isPublished) {
    if (enabled.contains(privateFolderKey)) return privateFolderKey;
  }
  if (isPublished && enabled.contains(publishedFolderKey)) {
    return publishedFolderKey;
  }
  if (place.visited && enabled.contains(visitedFolderKey)) {
    return visitedFolderKey;
  }
  return null;
}

/// Die Ordner, zu denen [place] gehört: sein eigener Ordner (sonst
/// „Gespeichert") und die automatischen Querschnitte.
Set<String> folderKeysForPlace(Place place, {required bool isPublished}) {
  final keys = <String>{place.listId ?? savedFolderKey};
  if (place.myRating != null && !isPublished) keys.add(privateFolderKey);
  if (isPublished) keys.add(publishedFolderKey);
  if (place.visited) keys.add(visitedFolderKey);
  return keys;
}

/// Ob [place] auf der Karte erscheint. Ein Ort ist sichtbar, wenn mindestens
/// einer seiner Ordner eingeschaltet ist – so holt „Private Bewertungen" seine
/// Orte auch dann zurück, wenn „Gespeichert" gerade ausgeblendet ist. Die
/// Ordner-Einstellung entscheidet; „Auf Karte ausblenden" am einzelnen Ort
/// wirkt nur in der Liste, nicht gegen einen eingeschalteten Ordner.
bool placeShownOnMap(
  Place place,
  Set<String> enabled, {
  required bool isPublished,
}) =>
    folderKeysForPlace(place, isPublished: isPublished).any(enabled.contains);
