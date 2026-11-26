import 'dart:convert';

import 'package:test/test.dart';
import 'package:open_maps_core/open_maps_core.dart';

void main() {
  group('GeoUri', () {
    test('baut die Schreibweise, die Mangrove akzeptiert', () {
      final uri = const GeoUri(
        lat: 52.372895,
        lon: 9.7396068,
        radius: 50,
        query: 'Peter Pane',
      ).build();
      expect(uri, 'geo:52.372895,9.739607?q=Peter%20Pane&u=50');
    });

    test('parst Query- und Matrix-Schreibweise', () {
      final a = GeoUri.tryParse('geo:52.372895,9.739607?q=Peter%20Pane&u=50');
      final b = GeoUri.tryParse('geo:52.372895,9.7396068;u=50;q=Peter%20Pane');
      expect(a?.radius, 50);
      expect(a?.query, 'Peter Pane');
      expect(b?.radius, 50);
      expect(b?.query, 'Peter Pane');
    });
  });

  group('Distanz', () {
    test('Hannover Mitte bis Maschsee liegt bei rund 2 km', () {
      final a = GeoPoint(52.3759, 9.7320);
      final b = GeoPoint(52.3560, 9.7530);
      final d = distanceMeters(a, b);
      expect(d, greaterThan(1500));
      expect(d, lessThan(3000));
    });
  });

  group('Place', () {
    test('überlebt JSON-Runde', () {
      final place = Place.create(
        lat: 52.3759,
        lon: 9.732,
        name: 'Testort',
        categoryId: 'cafe',
        source: PlaceSource.osm,
        sourceRef: 'osm:node/1',
      ).copyWith(myRating: 4, note: 'gut');
      final again = Place.tryFromJson(
        jsonDecode(jsonEncode(place.toJson())) as Map<String, dynamic>,
      );
      expect(again?.name, 'Testort');
      expect(again?.myRating, 4);
      expect(again?.note, 'gut');
      expect(again?.source, PlaceSource.osm);
      expect(again?.geo.build(), contains('q=Testort'));
    });

    test('Ordnerzuordnung lässt sich setzen und wieder aufheben', () {
      final place = Place.create(lat: 52.3759, lon: 9.732, name: 'Testort');
      expect(place.listId, isNull);

      final moved = place.copyWith(listId: 'folder-1');
      expect(moved.listId, 'folder-1');

      // null heißt zurück nach „Gespeichert".
      expect(moved.copyWith(listId: null).listId, isNull);
    });
  });
}
