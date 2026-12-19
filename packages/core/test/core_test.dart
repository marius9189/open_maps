import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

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

    test('ein kaputtes Prozent-Escape wird nicht zum Absturz', () {
      expect(GeoUri.tryParse('geo:52.37,9.73?q=100%')?.query, '100%');
      expect(GeoUri.tryParse('geo:52.37,9.73?q=%ZZ&u=50')?.query, '%ZZ');
      expect(GeoUri.tryParse('geo:52.37,9.73?q=%ZZ&u=50')?.radius, 50);
    });
  });

  group('IDs', () {
    const alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

    test('tragen die Zeit in den ersten zehn Zeichen', () {
      final at = DateTime.utc(2026, 11, 27, 9, 38, 12, 345);
      final id = newId(now: at, random: Random(7));
      expect(id.length, 26);
      expect(isValidId(id), isTrue);
      var millis = 0;
      for (final char in id.substring(0, 10).split('')) {
        millis = millis * 32 + alphabet.indexOf(char);
      }
      expect(millis, at.millisecondsSinceEpoch);
    });

    test('sind ohne Uhr monoton', () {
      final at = DateTime.utc(2026, 11, 27, 9, 38, 12, 345);
      final a = newId(now: at, random: Random(1));
      final b = newId(now: at, random: Random(1));
      expect(a.substring(0, 10), b.substring(0, 10));
      expect(a.compareTo(b), lessThanOrEqualTo(0));
    });
  });

  group('Fremde Daten', () {
    test('ein falsch typisiertes Feld wird zu null statt zu einem Absturz', () {
      final place = Place.tryFromJson({
        'id': '01ARZ3NDEKTSV4RRFFQ69G5FAV',
        'name': 'Bäckerei',
        'lat': 52.37,
        'lon': 9.73,
        'note': 3,
        'myRating': 'vier',
        'tags': 'kein Liste',
      });
      expect(place, isNotNull);
      expect(place!.note, isNull);
      expect(place.myRating, isNull);
      expect(place.tags, isEmpty);

      // Alte Datei ohne Datum: fest auf die Epoche, nicht auf „jetzt" – sonst
      // wandert die Zeile bei jedem Laden.
      expect(place.createdAt.millisecondsSinceEpoch, 0);
    });

    test('ReviewDraft weist eine Bewertung außerhalb der Skala zurück', () {
      Map<String, Object?> draft(Object? rating) => {
            'subject': 'geo:52.37,9.73',
            'rating': rating,
          };
      expect(ReviewDraft.tryFromJson(draft(3)), isNotNull);
      expect(ReviewDraft.tryFromJson(draft(0)), isNull);
      expect(ReviewDraft.tryFromJson(draft(6)), isNull);
    });

    test('ein POI mit nur einem OSM-Link ist nicht leer', () {
      expect(
        const PoiDetails(osmUrl: 'https://openstreetmap.org/node/1').isEmpty,
        isFalse,
      );
      // Der Name allein zählt nicht: er steht schon in der Kopfzeile.
      expect(const PoiDetails(name: 'Bäckerei').isEmpty, isTrue);
    });

    test('ein leerer Untertyp fällt auf die OSM-Klasse zurück', () {
      expect(categoryFromOsm('bakery', ''), 'bakery');
      expect(categoryFromOsm('shop', ''), 'other');
    });

    test('seal nimmt keine Rundenzahl an, die open später ablehnt', () {
      final vault = IdentityVault.seal(
        identity: ReviewIdentity.generate(),
        passphrase: 'ein sehr langes Passwort',
        iterations: IdentityVault.minIterations,
      );
      expect(vault['iter'], IdentityVault.minIterations);
      expect(
        () => IdentityVault.seal(
          identity: ReviewIdentity.generate(),
          passphrase: 'ein sehr langes Passwort',
          iterations: 1,
        ),
        throwsA(isA<VaultException>()),
      );
    });

    test('fromPkcs8 weist einen falschen Kopf ab', () {
      // Richtig lang, aber kein Schlüssel: darf nicht als Skalar gelesen
      // werden, sonst entsteht still ein falscher Schlüssel.
      expect(
        () => ReviewIdentity.fromPkcs8(Uint8List(138)),
        throwsArgumentError,
      );
      // Der eigene Umlauf bleibt lesbar.
      final identity = ReviewIdentity.generate();
      expect(
        ReviewIdentity.fromPkcs8(identity.toPkcs8()).fingerprint,
        identity.fingerprint,
      );
    });
  });

  group('Geo', () {
    test('Rechteck über den 180. Längengrad umschließt beide Ränder', () {
      const box = GeoBounds(-10, 170, 10, -170);
      expect(box.contains(const GeoPoint(0, 175)), isTrue);
      expect(box.contains(const GeoPoint(0, -175)), isTrue);
      expect(box.contains(const GeoPoint(0, 0)), isFalse);
    });

    test('boundsAround bleibt am Pol und über 180 hinaus gültig', () {
      final pole = boundsAround(const GeoPoint(89.99, 10), 50000);
      expect(pole.south, greaterThanOrEqualTo(-90));
      expect(pole.north, lessThanOrEqualTo(90));

      final meridian = boundsAround(const GeoPoint(0, 179.99), 50000);
      expect(meridian.west, inInclusiveRange(-180, 180));
      expect(meridian.east, inInclusiveRange(-180, 180));
    });
  });

  group('Suchtext', () {
    test('Sonderzeichen und Großschreibung zählen nicht', () {
      expect(normalizeSearchText("Bull's"), 'bulls');
      expect(normalizeSearchText('Bull’s'), 'bulls');
      expect(normalizeSearchText('  BULLS  '), 'bulls');
      expect(normalizeSearchText('Bäckerei-Str. 3'), 'backerei str 3');
      expect(normalizeSearchText('Café'), 'cafe');
      // Auch Tschechisch und Polnisch fallen auf ASCII zurück.
      expect(normalizeSearchText('Řeřicha'), 'rericha');
      expect(normalizeSearchText('Łódź'), 'lodz');
      expect(normalizeSearchText('Őrség'), 'orseg');
    });

    test('Adressen werden in ihre Teile zerlegt', () {
      expect(
        parseSearchAddress('Am Marstall 19, 30159 Hannover')?.label,
        'Am Marstall 19',
      );
      final comma = parseSearchAddress('Am Marstall 19, 30159 Hannover')!;
      expect(comma.street, 'Am Marstall');
      expect(comma.housenumber, '19');
      expect(comma.postcode, '30159');
      expect(comma.city, 'Hannover');

      final plain = parseSearchAddress('Am Marstall 19 30159 Hannover')!;
      expect(plain.postcode, '30159');
      expect(plain.city, 'Hannover');

      // Ort vor der Straße, mit und ohne Postleitzahl.
      final front = parseSearchAddress('Hannover, Am Marstall 19')!;
      expect(front.street, 'Am Marstall');
      expect(front.city, 'Hannover');
      final zipFront = parseSearchAddress('30159 Hannover, Am Marstall 19')!;
      expect(zipFront.postcode, '30159');
      expect(zipFront.city, 'Hannover');

      // Ohne Ort bleibt die Adresse trotzdem eine Adresse.
      final bare = parseSearchAddress('Am Marstall 19')!;
      expect(bare.postcode, isNull);
      expect(bare.city, isNull);

      expect(parseSearchAddress('Am Marstall 19a')?.housenumber, '19a');
      expect(parseSearchAddress('Am Marstall 19/21')?.housenumber, '19/21');
    });

    test('ohne Hausnummer ist es keine Adresse', () {
      expect(parseSearchAddress('Apotheke Linden'), isNull);
      expect(parseSearchAddress('30159 Hannover'), isNull);
      expect(parseSearchAddress('Am Marstall'), isNull);
    });

    test('Synonyme ergeben eigene Fassungen des Suchtexts', () {
      final variants = searchVariants('Hochschulsport Göttingen');
      expect(variants.first, 'hochschulsport gottingen');
      expect(variants, contains('unisport gottingen'));
      // Nur ganze Wörter, nichts angehängt.
      expect(searchVariants('unisportfest Bonn'), ['unisportfest bonn']);
      // Übersetzt gängige Begriffe, höchstens vier Fassungen.
      final pharmacy = searchVariants('Apotheke Paris');
      expect(pharmacy, contains('pharmacy paris'));
      expect(pharmacy, contains('pharmacie paris'));
      expect(pharmacy, hasLength(4));
      expect(searchVariants('Hbf München').first, 'hbf munchen');
      expect(searchVariants('Hbf München'), contains('hauptbahnhof munchen'));
      // Ohne Synonym bleibt es bei einer Anfrage.
      expect(searchVariants('Maschsee Hannover'), ['maschsee hannover']);
    });

    test('Synonymgruppen sind eindeutig und einzelne Wörter', () {
      final seen = <String>{};
      for (final group in searchSynonyms) {
        expect(group.length, greaterThanOrEqualTo(2), reason: group.join(','));
        final local = <String>{};
        for (final term in group) {
          final normalized = normalizeSearchText(term);
          expect(normalized, isNotEmpty, reason: term);
          expect(normalized.contains(' '), isFalse, reason: term);
          expect(local.add(normalized), isTrue, reason: term);
          expect(seen.add(normalized), isTrue, reason: '$term steht doppelt');
        }
      }
    });
  });

  group('Kategorien', () {
    test('Kiosk und Fahrradladen werden richtig getrennt', () {
      expect(categoryFromOsm('shop', 'kiosk'), 'convenience');
      expect(categoryFromOsm('shop', 'bicycle'), 'bicycle');
      expect(
          categoryFromOsm('shop', 'bicycle_repair_station'), 'bicycle_repair');
    });

    test('neue Alltagskategorien werden gemappt', () {
      expect(categoryFromOsm('shop', 'clothes'), 'clothes');
      expect(categoryFromOsm('shop', 'mobile_phone'), 'electronics');
      expect(categoryFromOsm('shop', 'furniture'), 'furniture');
      expect(categoryFromOsm('shop', 'doityourself'), 'hardware');
      expect(
          categoryFromOsm('amenity', 'place_of_worship'), 'place_of_worship');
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

    test('Alltagssynonyme treffen die passende Kategorie', () {
      expect(matchCategories('Hausarzt').first.id, 'doctors');
      expect(matchCategories('Uniklinik').first.id, 'hospital');
      expect(matchCategories('Kieferorthopäde').first.id, 'dentist');
      expect(matchCategories('Waschsalon').first.id, 'laundry');
      expect(matchCategories('Tiefgarage').first.id, 'parking');
      expect(matchCategories('Bioladen').first.id, 'supermarket');
      expect(matchCategories('Pizzeria').first.id, 'restaurant');
      expect(matchCategories('Paketstation').first.id, 'post');
      expect(matchCategories('S-Bahn').first.id, 'railway_station');
      expect(matchCategories('Tierpark').first.id, 'attraction');
      expect(matchCategories('Fewo').first.id, 'apartment');
      expect(matchCategories('Kunsthalle').first.id, 'gallery');
    });

    test('Kategoriealiase sind eindeutig und gehören zu einer Kategorie', () {
      final ids = placeCategories.map((category) => category.id).toSet();
      for (final entry in categoryAliases.entries) {
        expect(ids, contains(entry.key), reason: entry.key);
        final seen = <String>{};
        for (final term in entry.value) {
          final normalized = normalizeSearchText(term);
          expect(normalized, isNotEmpty, reason: term);
          expect(seen.add(normalized), isTrue, reason: '${entry.key}: $term');
        }
      }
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
        expect(osmTagsForCategory(category.id), isNotEmpty,
            reason: category.id);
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
