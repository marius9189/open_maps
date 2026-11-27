import 'dart:convert';

import 'package:open_maps_core/open_maps_core.dart';
import 'package:test/test.dart';

Place _place(
  String id, {
  String name = 'Ort',
  DateTime? updatedAt,
  DateTime? deletedAt,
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
          _place('a', name: 'Bäckerei'),
          _place('b', deletedAt: DateTime.utc(2026, 2, 1)),
        ],
        lists: [_list('l')],
        settings: const UserSettings(
          locale: 'de',
          wikiNearby: false,
          nickname: 'Ada',
        ),
        identity: identity,
      );

      final restored = UserDataDocument.tryFromJson(document.toJson());

      expect(restored, isNotNull);
      expect(restored!.places.map((p) => p.id), ['a', 'b']);
      expect(restored.places.last.isDeleted, isTrue);
      expect(restored.lists.single.name, 'Liste');
      expect(restored.settings.locale, 'de');
      expect(restored.settings.wikiNearby, isFalse);
      expect(restored.settings.nickname, 'Ada');
      expect(restored.identity?['kid'], identity['kid']);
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
          settings: const UserSettings(locale: 'en', nickname: 'Ada'),
        );

    test('offenes JSON lässt sich wieder einlesen', () {
      final text = UserDataFile.encode(document());

      expect(UserDataFile.isEncrypted(text), isFalse);
      expect(text, contains('Geheimer Ort'));
      final restored = UserDataFile.decode(text);
      expect(restored.places.single.name, 'Geheimer Ort');
      expect(restored.settings.nickname, 'Ada');
    });

    test('verschlüsselt nennt keinen Inhalt und öffnet nur mit Passphrase', () {
      final text = UserDataFile.encode(
        document(),
        passphrase: 'ein sehr langes Passwort',
        iterations: PassphraseCipher.minIterations,
      );

      expect(UserDataFile.isEncrypted(text), isTrue);
      expect(text, isNot(contains('Geheimer Ort')));
      expect(text, isNot(contains('Ada')));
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
  });
}
