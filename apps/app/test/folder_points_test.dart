import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps_core/open_maps_core.dart';
import 'package:open_maps/src/places/folder_points.dart';

Place _place({
  String id = 'p1',
  String? listId,
  bool visited = false,
  int? rating,
  bool hidden = false,
}) => Place(
  id: id,
  lat: 52.37,
  lon: 9.73,
  name: id,
  listId: listId,
  visited: visited,
  myRating: rating,
  hiddenOnMap: hidden,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

const _allFolders = {
  savedFolderKey,
  visitedFolderKey,
  publishedFolderKey,
  privateFolderKey,
  'l1',
};

void main() {
  test('ein ausgeblendeter Ordner verbirgt alle seine Orte', () {
    final place = _place(listId: 'l1');
    expect(
      placeShownOnMap(place, _allFolders, isPublished: false),
      isTrue,
    );
    expect(
      placeShownOnMap(
        place,
        _allFolders.difference(const {'l1'}),
        isPublished: false,
      ),
      isFalse,
    );
  });

  test('ein anderer sichtbarer Ordner holt den Ort zurück', () {
    final place = _place(listId: 'l1', visited: true);
    // „Gespeichert"/Liste aus, aber „Besucht" an: der Ort bleibt sichtbar.
    expect(
      placeShownOnMap(place, const {visitedFolderKey}, isPublished: false),
      isTrue,
    );
    expect(
      placeShownOnMap(place, const {'l1'}, isPublished: false),
      isTrue,
    );
    expect(
      placeShownOnMap(place, const {}, isPublished: false),
      isFalse,
    );
  });

  test('ein eingeschalteter Ordner zeigt auch einzeln ausgeblendete Orte', () {
    final place = _place(listId: 'l1', hidden: true);
    expect(
      placeShownOnMap(place, _allFolders, isPublished: false),
      isTrue,
    );
  });

  test('feste Zuordnung gewinnt gegen die automatischen Ordner', () {
    final place = _place(listId: 'l1', visited: true, rating: 4);
    // Eigener Ordner steht vor Besucht und vor Privat.
    expect(
      folderKeyForPlace(place, const {
        'l1',
        visitedFolderKey,
        privateFolderKey,
      }, isPublished: false),
      'l1',
    );
    expect(
      folderKeyForPlace(place, const {
        visitedFolderKey,
        privateFolderKey,
      }, isPublished: false),
      privateFolderKey,
    );
  });

  test('Gespeichert und Veröffentlicht folgen ihrer Zuordnung', () {
    final saved = _place();
    expect(
      folderKeyForPlace(saved, const {savedFolderKey}, isPublished: false),
      savedFolderKey,
    );
    final published = _place(id: 'p2');
    expect(
      folderKeyForPlace(published, const {
        publishedFolderKey,
      }, isPublished: true),
      publishedFolderKey,
    );
  });

  test('Farben sind je Ordner verschieden und bleiben bei sort stabil', () {
    final colors = {
      for (var sort = 1; sort <= 6; sort++)
        folderColorValue('l$sort', sort: sort),
    };
    expect(colors.length, 6);
    expect(
      folderColorValue('l1', sort: 1),
      folderColorValue('andere', sort: 1),
    );
    expect(folderColorHex('l1', sort: 1), matches(RegExp(r'^#[0-9a-f]{6}$')));
    expect(
      {
        folderColorValue(savedFolderKey),
        folderColorValue(visitedFolderKey),
        folderColorValue(publishedFolderKey),
        folderColorValue(privateFolderKey),
      }.length,
      4,
    );
  });
}
