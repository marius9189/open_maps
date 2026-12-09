import 'dart:convert';

import 'package:open_maps_core/open_maps_core.dart';
import 'package:test/test.dart';

Place _place(
  String id, {
  String name = 'Ort',
  DateTime? updatedAt,
  DateTime? deletedAt,
  List<ReviewImage> images = const [],
}) {
  final at = updatedAt ?? DateTime.utc(2026, 1, 1);
  return Place(
    id: id,
    lat: 52.37,
    lon: 9.73,
    name: name,
    createdAt: at,
    updatedAt: at,
    deletedAt: deletedAt,
    images: images,
  );
}

PlaceList _list(String id, {String name = 'Liste', DateTime? updatedAt}) {
  final at = updatedAt ?? DateTime.utc(2026, 1, 1);
  return PlaceList(id: id, name: name, createdAt: at, updatedAt: at);
}

void main() {
  group('UserDataDocument', () {
    test('nimmt Orte, Grabsteine, Listen und Einstellungen mit', () {
      final identity = IdentityVault.seal(
        identity: ReviewIdentity.generate(),
        passphrase: 'ein sehr langes Passwort',
        iterations: IdentityVault.minIterations,
      );
      final document = UserDataDocument(
        exportedAt: DateTime.utc(2026, 11, 27),
        places: [
          _place(
            'a',
            name: 'Bäckerei',
            images: const [
              ReviewImage(src: 'data:image/jpeg;base64,AAAA', label: 'Theke'),
            ],
          ),
          _place('b', deletedAt: DateTime.utc(2026, 2, 1)).copyWith(
            hiddenOnMap: true,
          ),
          _place('c', name: 'Steintor').copyWith(
            address: 'Lange Laube 16',
            website: 'https://baba-mia.de',
            phone: '+49 511 6049',
            openingHours: 'Mo-Su 10:00-22:00',
          ),
        ],
        lists: [_list('l')],
        reports: [
          PoiReport(
            id: 'r1',
            kind: PoiReportKind.hours,
            title: 'Bäckerei',
            point: const GeoPoint(52.37, 9.73),
            osmRef: 'osm:node/1',
            placeId: 'p1',
            newValue: 'Mo–Fr 7–18',
            attributes: {'addr': 'Lister Meile 12'},
            message: 'seit Montag',
            text: 'Korrektur …',
            noteId: 42,
            noteUrl: 'https://www.openstreetmap.org/note/42',
            state: PoiReportState.sent,
            lastComment: 'Danke, eingetragen.',
            createdAt: DateTime.utc(2026, 11, 20),
            updatedAt: DateTime.utc(2026, 11, 20),
          ),
        ],
        settings: const UserSettings(
          locale: 'de',
          wikiNearby: false,
          osmAskBeforeAnonymous: false,
          osmUsername: 'ada_maps',
          showReviewPoints: false,
          folderPoints: const {'visited': true, 'list-1': true},
          serviceOverrides: const {
            'photon': 'https://photon.example',
            'overpass': ['https://overpass.example/api'],
          },
        ),
        identities: [identity],
      );

      final restored = UserDataDocument.tryFromJson(document.toJson());

      expect(restored, isNotNull);
      expect(restored!.places.map((p) => p.id), ['a', 'b', 'c']);
      expect(restored.places[1].isDeleted, isTrue);
      expect(restored.places[1].hiddenOnMap, isTrue);
      expect(restored.places.first.images, const [
        ReviewImage(src: 'data:image/jpeg;base64,AAAA', label: 'Theke'),
      ]);
      // Eigene Angaben am Ort gehen mit: Adresse, Website, Telefon, Zeiten.
      expect(restored.places.last.address, 'Lange Laube 16');
      expect(restored.places.last.website, 'https://baba-mia.de');
      expect(restored.places.last.phone, '+49 511 6049');
      expect(restored.places.last.openingHours, 'Mo-Su 10:00-22:00');
      expect(restored.places.last.osmAttributes['addr'], 'Lange Laube 16');
      expect(restored.lists.single.name, 'Liste');
      expect(restored.reports.single.noteId, 42);
      expect(restored.reports.single.state, PoiReportState.sent);
      expect(restored.reports.single.osmRef, 'osm:node/1');
      expect(restored.settings.showReviewPoints, isFalse);
      expect(restored.settings.folderPoints, {'visited': true, 'list-1': true});
      expect(restored.reports.single.placeId, 'p1');
      expect(restored.reports.single.newValue, 'Mo–Fr 7–18');
      expect(restored.reports.single.attributes?['addr'], 'Lister Meile 12');
      expect(restored.reports.single.message, 'seit Montag');
      expect(restored.reports.single.text, 'Korrektur …');
      expect(restored.reports.single.lastComment, 'Danke, eingetragen.');
      expect(restored.settings.locale, 'de');
      expect(restored.settings.wikiNearby, isFalse);
      expect(restored.settings.osmAskBeforeAnonymous, isFalse);
      expect(restored.settings.osmUsername, 'ada_maps');
      expect(
        restored.settings.serviceOverrides?['photon'],
        'https://photon.example',
      );
      expect(
        restored.settings.serviceOverrides?['overpass'],
        ['https://overpass.example/api'],
      );
      // Zugangsmittel gehören nicht in den Export – auch nicht als Feldname.
      final json = jsonEncode(document.toJson());
      expect(json.contains('token'), isFalse);
      expect(json.contains('accessToken'), isFalse);
      expect(restored.identities.single['kid'], identity['kid']);
    });

    test('nimmt mehrere Identitäten mit und liest alte Einzeldateien', () {
      final first = IdentityVault.seal(
        identity: ReviewIdentity.generate(),
        passphrase: 'ein sehr langes Passwort',
        iterations: IdentityVault.minIterations,
      );
      final second = IdentityVault.sealV2(
        identity: ReviewIdentity.generate(),
        passphrase: 'ein sehr langes Passwort',
        memoryKiB: IdentityVault.minArgonMemoryKiB,
        iterations: 1,
      );
      final document = UserDataDocument(
        exportedAt: DateTime.utc(2026, 11, 27),
        identities: [first, second],
      );

      final restored = UserDataDocument.tryFromJson(document.toJson());
      expect(restored!.identities, hasLength(2));
      expect(restored.identities.first['kid'], first['kid']);

      // Alte Dateien tragen genau einen Umschlag unter `identity`.
      final legacy = {
        'format': UserDataDocument.format,
        'version': UserDataDocument.version,
        'exportedAt': '2026-11-27T00:00:00.000Z',
        'identity': first,
      };
      final old = UserDataDocument.tryFromJson(legacy);
      expect(old!.identities, hasLength(1));
      expect(old.identities.first['kid'], first['kid']);
    });

    test('nimmt die Profilbildungs-Einstellungen mit', () {
      const settings = UserSettings(
        preventProfiling: true,
        reviewsPerIdentity: 5,
      );
      final restored = UserSettings.tryFromJson(settings.toJson());
      expect(restored!.preventProfiling, isTrue);
      expect(restored.reviewsPerIdentity, 5);
      expect(
        UserSettings.tryFromJson({'reviewsPerIdentity': 1})!.reviewsPerIdentity,
        2,
      );
      expect(
        UserSettings.tryFromJson({'reviewsPerIdentity': 999})!
            .reviewsPerIdentity,
        100,
      );
    });

    test('nimmt Ordner-Sichtbarkeit mit und verwirft Unbekanntes', () {
      const settings = UserSettings(
        folderPoints: const {'saved': true, 'list-1': false},
      );
      final restored = UserSettings.tryFromJson(settings.toJson());
      expect(restored!.folderPoints, {'saved': true, 'list-1': false});
      expect(UserSettings.tryFromJson({})!.folderPoints, isEmpty);
      expect(
        UserSettings.tryFromJson({
          'folderPoints': {
            'saved': 'ja',
            'visited': true,
            3: true,
            'list-2': false,
          },
        })!.folderPoints,
        {'visited': true, 'list-2': false},
      );
    });

    test('ein reiner Identitäten-Export lässt Einstellungen weg', () {
      final vault = IdentityVault.seal(
        identity: ReviewIdentity.generate(),
        passphrase: 'ein sehr langes Passwort',
        iterations: IdentityVault.minIterations,
      );
      final document = UserDataDocument(
        exportedAt: DateTime.utc(2026, 11, 27),
        includeSettings: false,
        identities: [vault],
      );

      final json = document.toJson();
      expect(json.containsKey('settings'), isFalse);
      final restored = UserDataDocument.tryFromJson(json);
      expect(restored!.includeSettings, isFalse);
      expect(restored.identities, hasLength(1));
    });

    test('überspringt beschädigte Identitäten und zählt sie', () {
      final vault = IdentityVault.sealV2(
        identity: ReviewIdentity.generate(),
        passphrase: 'ein sehr langes Passwort',
        memoryKiB: IdentityVault.minArgonMemoryKiB,
        iterations: 1,
      );
      final document = UserDataDocument(
        exportedAt: DateTime.utc(2026, 11, 27),
        identities: [
          <String, dynamic>{'v': 2, 'kid': vault['kid']},
          vault,
        ],
      );

      final restored = UserDataDocument.tryFromJson(document.toJson());

      expect(restored!.identities, hasLength(1));
      expect(restored.rejectedIdentities, 1);
    });

    test('weist fremde Formen ab', () {
      expect(
          UserDataDocument.tryFromJson({'format': 'x', 'version': 1}), isNull);
      expect(
          UserDataDocument.tryFromJson({'format': 'open-maps-data'}), isNull);
    });

    test('überspringt eine unlesbare Zeile, ohne den Rest zu verlieren', () {
      final document = UserDataDocument(
        exportedAt: DateTime.utc(2026, 11, 27),
        places: [_place('a')],
      ).toJson();
      (document['places'] as List).add({'id': 7});

      final restored = UserDataDocument.tryFromJson(document);

      expect(restored!.places.single.id, 'a');
    });
  });

  group('PlaceList', () {
    test('eine alte Liste ohne updatedAt erbt das Anlagedatum', () {
      final list = PlaceList.tryFromJson({
        'id': 'l',
        'name': 'Liste',
        'createdAt': '2026-01-01T00:00:00.000Z',
      });

      expect(list, isNotNull);
      expect(list!.updatedAt, list.createdAt);
    });
  });

  group('UserDataFile', () {
    UserDataDocument document() => UserDataDocument(
          exportedAt: DateTime.utc(2026, 11, 27),
          places: [_place('a', name: 'Geheimer Ort')],
          lists: [_list('l')],
          settings: const UserSettings(locale: 'en', wikiNearby: false),
        );

    test('offenes JSON lässt sich wieder einlesen', () {
      final text = UserDataFile.encode(document());

      expect(UserDataFile.isEncrypted(text), isFalse);
      expect(text, contains('Geheimer Ort'));
      final restored = UserDataFile.decode(text);
      expect(restored.places.single.name, 'Geheimer Ort');
      expect(restored.settings.wikiNearby, isFalse);
    });

    test('verschlüsselt nennt keinen Inhalt und öffnet nur mit Passphrase', () {
      final text = UserDataFile.encode(
        document(),
        passphrase: 'ein sehr langes Passwort',
        iterations: PassphraseCipher.minIterations,
      );

      expect(UserDataFile.isEncrypted(text), isTrue);
      expect(text, isNot(contains('Geheimer Ort')));
      expect(
        () => UserDataFile.decode(text, passphrase: 'falsch aber lang genug'),
        throwsA(isA<UserDataException>()),
      );
      final restored = UserDataFile.decode(
        text,
        passphrase: 'ein sehr langes Passwort',
      );
      expect(restored.places.single.name, 'Geheimer Ort');
    });

    test('neue Exporte nutzen Argon2id', () {
      final text = UserDataFile.encode(
        document(),
        passphrase: 'ein sehr langes Passwort',
      );

      final json = jsonDecode(text) as Map<String, dynamic>;
      expect(json['kdf'], 'argon2id');
      expect(json['version'], UserDataFile.argonVersion);
      final restored = UserDataFile.decode(
        text,
        passphrase: 'ein sehr langes Passwort',
      );
      expect(restored.places.single.name, 'Geheimer Ort');
    });

    test('liest alte PBKDF2-Exporte weiter', () {
      final text = UserDataFile.encode(
        document(),
        passphrase: 'ein sehr langes Passwort',
        useArgon2: false,
        iterations: PassphraseCipher.minIterations,
      );

      final json = jsonDecode(text) as Map<String, dynamic>;
      expect(json['kdf'], 'pbkdf2-hmac-sha256');
      expect(json['version'], 1);
      final restored = UserDataFile.decode(
        text,
        passphrase: 'ein sehr langes Passwort',
      );
      expect(restored.places.single.name, 'Geheimer Ort');
    });

    test('verlangt beim Verschlüsseln eine ausreichend lange Passphrase', () {
      expect(
        () => UserDataFile.encode(document(), passphrase: 'kurz'),
        throwsA(isA<UserDataException>()),
      );
    });

    test('derselbe Umschlag trägt auch einen rohen Sync-Schlüssel', () {
      final key = PassphraseCipher.randomBytes(SecretBox.keyLength);
      final text = UserDataFile.encodeWithKey(document(), key);

      expect(UserDataFile.isEncrypted(text), isTrue);
      expect(text, isNot(contains('Geheimer Ort')));
      expect(
        () => UserDataFile.decode(text, passphrase: 'ein sehr langes Passwort'),
        throwsA(isA<UserDataException>()),
      );
      final restored = UserDataFile.decodeWithKey(text, key);
      expect(restored.places.single.name, 'Geheimer Ort');
    });

    test('weist eine veränderte Datei ab', () {
      final text = UserDataFile.encode(
        document(),
        passphrase: 'ein sehr langes Passwort',
        iterations: PassphraseCipher.minIterations,
      );
      final json = jsonDecode(text) as Map<String, dynamic>;
      final sealed = json['data'] as String;
      json['data'] = sealed.substring(0, sealed.length - 4) +
          (sealed.endsWith('AAAA') ? 'BBBB' : 'AAAA');

      expect(
        () => UserDataFile.decode(
          jsonEncode(json),
          passphrase: 'ein sehr langes Passwort',
        ),
        throwsA(isA<UserDataException>()),
      );
    });

    test('trägt einen unbekannten Umschlag nicht mit', () {
      expect(
        () => UserDataFile.decode('{"format":"anderes","version":1}'),
        throwsA(isA<UserDataException>()),
      );
      expect(
        () => UserDataFile.decode('kein json'),
        throwsA(isA<UserDataException>()),
      );
    });
  });

  group('UserDataMerge', () {
    test('jüngere Fassung gewinnt, bei Gleichstand bleibt der lokale Stand',
        () {
      final merge = UserDataMerge.of(
        incoming: UserDataDocument(
          exportedAt: DateTime.utc(2026, 11, 27),
          places: [
            _place('neu', updatedAt: DateTime.utc(2026, 3, 1)),
            _place('alt', updatedAt: DateTime.utc(2025, 1, 1)),
            _place('gleich', updatedAt: DateTime.utc(2026, 1, 1)),
          ],
        ),
        currentPlaces: [
          _place('alt',
              name: 'lokal neuer', updatedAt: DateTime.utc(2026, 2, 1)),
          _place('gleich', name: 'lokal', updatedAt: DateTime.utc(2026, 1, 1)),
        ],
        currentLists: const [],
      );

      expect(merge.places.map((p) => p.id), ['neu']);
      expect(merge.placesKept, 2);
      expect(merge.placesAdded, 1);
      expect(merge.placesOverwritten, 0);
    });

    test('Bilder wandern mit der jüngeren Fassung des Ortes', () {
      final merge = UserDataMerge.of(
        incoming: UserDataDocument(
          exportedAt: DateTime.utc(2026, 11, 27),
          places: [
            _place(
              'a',
              updatedAt: DateTime.utc(2026, 3, 1),
              images: const [
                ReviewImage(src: 'https://files.mangrove.reviews/a'),
              ],
            ),
          ],
        ),
        currentPlaces: [_place('a', updatedAt: DateTime.utc(2026, 1, 1))],
        currentLists: const [],
      );

      expect(merge.places.single.images, const [
        ReviewImage(src: 'https://files.mangrove.reviews/a'),
      ]);
      expect(merge.placesOverwritten, 1);
    });

    test('ein neuerer Grabstein setzt sich durch', () {
      final merge = UserDataMerge.of(
        incoming: UserDataDocument(
          exportedAt: DateTime.utc(2026, 11, 27),
          places: [
            _place(
              'a',
              updatedAt: DateTime.utc(2026, 3, 1),
              deletedAt: DateTime.utc(2026, 3, 1),
            ),
          ],
        ),
        currentPlaces: [_place('a', updatedAt: DateTime.utc(2026, 1, 1))],
        currentLists: const [],
      );

      expect(merge.places.single.isDeleted, isTrue);
      expect(merge.placesKept, 0);
      expect(merge.placesOverwritten, 1);
    });

    test('auch Listen folgen der jüngeren Fassung', () {
      final merge = UserDataMerge.of(
        incoming: UserDataDocument(
          exportedAt: DateTime.utc(2026, 11, 27),
          lists: [
            _list('neu', updatedAt: DateTime.utc(2026, 3, 1)),
            _list('alt',
                name: 'importiert', updatedAt: DateTime.utc(2025, 1, 1)),
          ],
        ),
        currentPlaces: const [],
        currentLists: [
          _list('alt',
              name: 'lokal neuer', updatedAt: DateTime.utc(2026, 2, 1)),
        ],
      );

      expect(merge.lists.map((l) => l.id), ['neu']);
      expect(merge.listsKept, 1);
    });

    test('Meldungen folgen der jüngeren Fassung und der OSM-Notiz', () {
      PoiReport report(
        String id, {
        required DateTime at,
        int? noteId,
        PoiReportState state = PoiReportState.sent,
      }) =>
          PoiReport(
            id: id,
            kind: PoiReportKind.hours,
            title: 'Bäckerei',
            point: const GeoPoint(52.37, 9.73),
            noteId: noteId,
            state: state,
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: at,
          );

      final merge = UserDataMerge.of(
        incoming: UserDataDocument(
          exportedAt: DateTime.utc(2026, 11, 27),
          reports: [
            // Gleiche Notiz, anderes Gerät, jünger: der Stand gewinnt, die
            // lokale Kennung bleibt.
            report('fremd',
                at: DateTime.utc(2026, 3, 1),
                noteId: 7,
                state: PoiReportState.resolved),
            report('alt', at: DateTime.utc(2025, 1, 1), noteId: 8),
            report('neu', at: DateTime.utc(2026, 3, 1)),
          ],
        ),
        currentPlaces: const [],
        currentLists: const [],
        currentReports: [
          report('lokal', at: DateTime.utc(2026, 1, 1), noteId: 7),
          report('alt', at: DateTime.utc(2026, 2, 1), noteId: 8),
        ],
      );

      expect(merge.reports.map((r) => r.id), ['lokal', 'neu']);
      expect(merge.reports.first.state, PoiReportState.resolved);
      expect(merge.reportsKept, 1);
      expect(merge.reportsAdded, 1);
      expect(merge.reportsOverwritten, 1);
    });
  });
}
