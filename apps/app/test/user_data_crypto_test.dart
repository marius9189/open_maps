import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/src/storage/user_data_crypto.dart';
import 'package:open_maps_core/open_maps_core.dart';

void main() {
  UserDataDocument document() => UserDataDocument(
        exportedAt: DateTime.utc(2026, 1, 1),
        places: [
          Place(
            id: 'a',
            lat: 52.37,
            lon: 9.73,
            name: 'Café',
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        ],
      );

  test('verschlüsselt und entschlüsselt den Datenexport im Isolate', () async {
    final text = await encodeUserData(
      document(),
      passphrase: 'ein sehr langes Passwort',
      useIsolate: true,
    );

    expect(text, isNot(contains('Café')));
    final restored = await decodeUserData(
      text,
      passphrase: 'ein sehr langes Passwort',
      useIsolate: true,
    );
    expect(restored.places.single.name, 'Café');
  });

  test('meldet eine falsche Passphrase aus dem Isolate', () async {
    final text = await encodeUserData(
      document(),
      passphrase: 'ein sehr langes Passwort',
      useIsolate: true,
    );

    await expectLater(
      decodeUserData(
        text,
        passphrase: 'falsch aber lang genug',
        useIsolate: true,
      ),
      throwsA(isA<UserDataException>()),
    );
  });

  test('behält die Zahl verworfener IDs über das Isolate', () async {
    final text = await encodeUserData(
      UserDataDocument(
        exportedAt: DateTime.utc(2026, 1, 1),
        identities: [
          <String, dynamic>{'v': 2, 'kid': 'x'},
        ],
      ),
      passphrase: 'ein sehr langes Passwort',
      useIsolate: true,
    );

    final restored = await decodeUserData(
      text,
      passphrase: 'ein sehr langes Passwort',
      useIsolate: true,
    );
    expect(restored.identities, isEmpty);
    expect(restored.rejectedIdentities, 1);
  });
}
