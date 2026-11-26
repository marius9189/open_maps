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

  group('Suchtext', () {
    test('Sonderzeichen und Großschreibung zählen nicht', () {
      expect(normalizeSearchText("Bull's"), 'bulls');
      expect(normalizeSearchText('Bull’s'), 'bulls');
      expect(normalizeSearchText('  BULLS  '), 'bulls');
      expect(normalizeSearchText('Bäckerei-Str. 3'), 'backerei str 3');
      expect(normalizeSearchText('Café'), 'cafe');
    });

    test('Synonyme ergeben eigene Fassungen des Suchtexts', () {
      final variants = searchVariants('Hochschulsport Göttingen');
      expect(variants.first, 'hochschulsport gottingen');
      expect(variants, contains('unisport gottingen'));
      // Nur ganze Wörter, nichts angehängt.
      expect(searchVariants('unisportfest Bonn'), ['unisportfest bonn']);
      // Ohne Synonym bleibt es bei einer Anfrage.
      expect(searchVariants('Apotheke Linden'), ['apotheke linden']);
    });
  });

  group('Kategorien', () {
    test('Kiosk und Fahrradladen werden richtig getrennt', () {
      expect(categoryFromOsm('shop', 'kiosk'), 'convenience');
      expect(categoryFromOsm('shop', 'bicycle'), 'bicycle');
      expect(categoryFromOsm('shop', 'bicycle_repair_station'), 'bicycle_repair');
    });

    test('neue Alltagskategorien werden gemappt', () {
      expect(categoryFromOsm('shop', 'clothes'), 'clothes');
      expect(categoryFromOsm('shop', 'mobile_phone'), 'electronics');
      expect(categoryFromOsm('shop', 'furniture'), 'furniture');
      expect(categoryFromOsm('shop', 'doityourself'), 'hardware');
      expect(categoryFromOsm('amenity', 'place_of_worship'), 'place_of_worship');
      expect(categoryFromOsm('amenity', 'townhall'), 'townhall');
      expect(categoryFromOsm('tourism', 'attraction'), 'attraction');
      expect(categoryFromOsm('tourism', 'camp_site'), 'camp_site');
      expect(categoryFromOsm('tourism', 'apartment'), 'apartment');
      expect(categoryFromOsm('railway', 'station'), 'railway_station');
      expect(categoryFromOsm('leisure', 'fitness_centre'), 'fitness_centre');
    });

    test('jede Kategorie gehört zu einer bekannten Gruppe', () {
      final groups = {for (final group in categoryGroups) group.id: group};
      expect(groups.length, categoryGroups.length);
      for (final category in placeCategories) {
        final group = groups[category.group];
        expect(group, isNotNull, reason: category.id);
      }
    });

    test('jede Kategorie-ID ist eindeutig und auflösbar', () {
      final ids = placeCategories.map((category) => category.id).toSet();
      expect(ids.length, placeCategories.length);
      expect(categoryById('clothes')?.group, 'einkaufen');
      expect(categoryById('place_of_worship')?.group, 'sonstiges');
    });
  });

  group('Kategoriensuche', () {
    test('findet Kategorien über Namen und Synonyme', () {
      expect(matchCategories('Klamotten').first.id, 'clothes');
      expect(matchCategories('Kleid').first.id, 'clothes');
      expect(matchCategories('Schuhe').first.id, 'shoes');
      expect(matchCategories('Apotheken').first.id, 'pharmacy');
      expect(matchCategories('Kneipe').first.id, 'pub');
      expect(matchCategories('Fahrradwerkstatt').first.id, 'bicycle_repair');
      expect(matchCategories('Bäckereien').first.id, 'bakery');
      expect(matchCategories('Apotheke Linden'), isEmpty);
      expect(matchCategories('Essen'), isEmpty);
    });

    test('das Label der Oberfläche zählt mit', () {
      final english = {'bakery': 'Bakery'};
      expect(
        matchCategories('Bakery', label: (id) => english[id] ?? id).first.id,
        'bakery',
      );
    });

    test('jede Kategorie hat OSM-Tags außer Sonstiges', () {
      for (final category in placeCategories.where((c) => c.id != 'other')) {
        expect(osmTagsForCategory(category.id), isNotEmpty, reason: category.id);
      }
    });

    test('OSM-Tags passen zur jeweiligen Kategorie', () {
      for (final entry in categoryOsmTags.entries) {
        for (final tag in entry.value) {
          final parts = tag.split('=');
          expect(parts.length, 2, reason: tag);
          expect(categoryFromOsm(parts[0], parts[1]), entry.key, reason: tag);
        }
      }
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
