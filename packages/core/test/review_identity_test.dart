import 'dart:convert';
import 'dart:typed_data';

import 'package:open_maps_core/open_maps_core.dart';
import 'package:pointycastle/api.dart';
import 'package:pointycastle/digests/sha256.dart';
import 'package:pointycastle/ecc/api.dart';
import 'package:pointycastle/ecc/curves/secp256r1.dart';
import 'package:pointycastle/macs/hmac.dart';
import 'package:pointycastle/signers/ecdsa_signer.dart';
import 'package:test/test.dart';

/// Ein Wegwerfschlüssel, mit Node erzeugt (`prime256v1`), damit die
/// Kodierung gegen eine zweite Umsetzung geprüft wird und nicht nur gegen
/// sich selbst.
///
/// Der private Teil steht damit öffentlich im Repository. Deshalb: **nur für
/// diesen Test.** Diesen Schlüssel niemals zum Signieren einer eingereichten
/// Bewertung verwenden, auch nicht für ein Testsubjekt – sonst kann jeder,
/// der das Repository liest, Bewertungen unter dieser Kennung fälschen. Für
/// Proben gegen die echte API einen Schlüssel erzeugen, der nirgends
/// auftaucht.
const _fixturePkcs8Hex =
    '308187020100301306072a8648ce3d020106082a8648ce3d030107046d306b0201010420'
    '5d907c017ce175fdad95357dfeadc372e5f0f0afd09e649aa5929e1e8d5a5c7c'
    'a14403420004040f29e047de362db307e81782468b32d48cb12f06d94e24de5de71f9ded'
    '0aee5cbfa7daddd24c3cabe84e846e33bb6b38559d12b57a8206a0bc1a198977234e';

const _fixturePem =
    '-----BEGIN PUBLIC KEY-----'
    'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEBA8p4EfeNi2zB+gXgkaLMtSMsS8G'
    '2U4k3l3nH53tCu5cv6fa3dJMPKvoToRuM7trOFWdErV6ggagvBoZiXcjTg=='
    '-----END PUBLIC KEY-----';

/// Dieselben Koordinaten, die Nodes `publicKey.export({format: 'jwk'})`
/// liefert.
const _fixtureJwkX = 'BA8p4EfeNi2zB-gXgkaLMtSMsS8G2U4k3l3nH53tCu4';
const _fixtureJwkY = 'XL-n2t3STDyr6E6EbjO7azhVnRK1eoIGoLwaGYl3I04';

Uint8List _fixtureBytes() {
  final out = Uint8List(_fixturePkcs8Hex.length ~/ 2);
  for (var i = 0; i < out.length; i++) {
    out[i] = int.parse(_fixturePkcs8Hex.substring(i * 2, i * 2 + 2), radix: 16);
  }
  return out;
}

void main() {
  group('ReviewIdentity', () {
    test('erzeugt einen 138-Byte-PKCS#8-Schlüssel, der sich wieder einlesen lässt',
        () {
      final identity = ReviewIdentity.generate();
      final der = identity.toPkcs8();
      expect(der.length, 138);

      final again = ReviewIdentity.fromPkcs8(der);
      expect(again.publicKeyPem, identity.publicKeyPem);
    });

    test('liest den mit Node erzeugten Schlüssel und trifft dessen SPKI', () {
      final identity = ReviewIdentity.fromPkcs8(_fixtureBytes());
      expect(identity.publicKeyDer.length, 91);
      expect(identity.publicKeyPem, _fixturePem);
      // Derselbe SHA-256-Abdruck, den Node über den SPKI rechnet.
      expect(identity.fingerprint, '4F5F 398F 2E8F A7B4');
      expect(
        ReviewIdentity.generate().fingerprint,
        isNot(identity.fingerprint),
      );
    });

    test('verweigert fremde Längen', () {
      expect(() => ReviewIdentity.fromPkcs8(Uint8List(10)), throwsArgumentError);
    });

    test('signiert ein JWT, dessen Signatur zum öffentlichen Schlüssel passt',
        () {
      final identity = ReviewIdentity.fromPkcs8(_fixtureBytes());
      final jwt = identity.signReview(
        subject: 'geo:52.37,9.73?q=Caf%C3%A9&u=25',
        rating: 75,
        opinion: ' Guter Kaffee ',
        iat: DateTime.fromMillisecondsSinceEpoch(1700000000 * 1000, isUtc: true),
        clientId: 'https://example.org',
      );

      final parts = jwt.split('.');
      expect(parts, hasLength(3));

      final header = jsonDecode(utf8.decode(base64Url.decode(_pad(parts[0])))) as Map;
      expect(header['alg'], 'ES256');
      expect(header['typ'], 'JWT');
      expect(header['kid'], _fixturePem);
      // `jwk` ist laut Standard Pflicht, neben `kid` – Mangrove liest es als
      // JSON-String, nicht als Objekt.
      final jwk = jsonDecode(header['jwk'] as String) as Map;
      expect(jwk['kty'], 'EC');
      expect(jwk['crv'], 'P-256');
      expect(jwk['key_ops'], ['verify']);
      expect(jwk['x'], _fixtureJwkX);
      expect(jwk['y'], _fixtureJwkY);

      final payload =
          jsonDecode(utf8.decode(base64Url.decode(_pad(parts[1])))) as Map;
      expect(payload['sub'], 'geo:52.37,9.73?q=Caf%C3%A9&u=25');
      expect(payload['rating'], 75);
      expect(payload['opinion'], 'Guter Kaffee');
      expect(payload['iat'], 1700000000);
      expect(payload['metadata'], {
        'license': 'CC-BY-SA-4.0',
        'client_id': 'https://example.org',
      });

      expect(
        _verifies(
          identity.publicKeyPoint,
          utf8.encode('${parts[0]}.${parts[1]}'),
          base64Url.decode(_pad(parts[2])),
        ),
        isTrue,
        reason: 'Signatur muss zum eigenen öffentlichen Schlüssel passen',
      );
    });

    test('weist Bewertungen außerhalb der Skala zurück', () {
      final identity = ReviewIdentity.generate();
      expect(
        () => identity.signReview(subject: 'https://example.com', rating: 101),
        throwsArgumentError,
      );
    });

    test('weist eine zu lange Notiz zurück', () {
      final identity = ReviewIdentity.generate();
      expect(
        () => identity.signReview(
          subject: 'https://example.com',
          rating: 3,
          opinion: 'x' * (ReviewIdentity.maxOpinionLength + 1),
        ),
        throwsArgumentError,
      );
      // Genau die Grenze geht noch durch.
      identity.signReview(
        subject: 'https://example.com',
        rating: 3,
        opinion: 'x' * ReviewIdentity.maxOpinionLength,
      );
    });

    test('nimmt den Nickname getrimmt mit', () {
      final identity = ReviewIdentity.generate();
      final payload = _payloadOf(identity, nickname: '  Ada  ');
      expect(payload['metadata']['nickname'], 'Ada');
    });

    test('lässt einen leeren Nickname weg und weist einen zu langen zurück', () {
      final identity = ReviewIdentity.generate();
      expect(
        _payloadOf(identity, nickname: '   ').toString(),
        isNot(contains('nickname')),
      );
      expect(
        () => identity.signReview(
          subject: 'https://example.com',
          rating: 3,
          nickname: 'x' * (ReviewIdentity.maxNicknameLength + 1),
        ),
        throwsArgumentError,
      );
      identity.signReview(
        subject: 'https://example.com',
        rating: 3,
        nickname: 'x' * ReviewIdentity.maxNicknameLength,
      );
    });
  });

  group('Bewertungsskala', () {
    test('rechnet Sterne und Mangrove-Punkte ineinander um', () {
      expect(starsToRating(1), 0);
      expect(starsToRating(3), 50);
      expect(starsToRating(5), 100);
      expect(ratingToStars(0), 1);
      expect(ratingToStars(50), 3);
      expect(ratingToStars(100), 5);
    });
  });

  group('IdentityVault', () {
    test('umschließt den Schlüssel und öffnet ihn mit derselben Passphrase', () {
      final identity = ReviewIdentity.generate();
      final blob = IdentityVault.seal(
        identity: identity,
        passphrase: 'ein-langes-geheimnis',
        iterations: IdentityVault.minIterations,
      );

      expect(IdentityVault.kidOf(blob), identity.publicKeyPem);
      expect(IdentityVault.isVault(blob), isTrue);
      expect(jsonEncode(blob), isNot(contains('5d907c')));
      expect(IdentityVault.open(blob, 'ein-langes-geheimnis').publicKeyPem,
          identity.publicKeyPem);
    });

    test('v2 nutzt Argon2id und bindet die Parameter an das Chiffrat', () {
      final identity = ReviewIdentity.generate();
      final blob = IdentityVault.sealV2(
        identity: identity,
        passphrase: 'ein-langes-geheimnis',
        memoryKiB: IdentityVault.minArgonMemoryKiB,
        iterations: 1,
        nickname: 'Ada',
      );

      expect(blob['v'], 2);
      expect(blob['kdf'], 'argon2id');
      expect(IdentityVault.nicknameOf(blob), 'Ada');
      expect(IdentityVault.isVault(blob), isTrue);
      expect(IdentityVault.open(blob, 'ein-langes-geheimnis').publicKeyPem,
          identity.publicKeyPem);

      // Ein verändertes Argon2-Parameterfeld ist nicht mehr durch die AAD
      // gedeckt und muss auffallen.
      final broken = <String, dynamic>{
        ...blob,
        'mem': (blob['mem'] as int) + 1,
      };
      expect(
        () => IdentityVault.open(broken, 'ein-langes-geheimnis'),
        throwsA(isA<VaultException>()),
      );
    });

    test('v2 verweigert unsinnige Argon2-Parameter', () {
      for (final bad in <Map<String, int>>[
        {'memoryKiB': IdentityVault.minArgonMemoryKiB - 1},
        {'iterations': 0},
        {'lanes': 0},
        {'lanes': IdentityVault.maxArgonLanes + 1},
      ]) {
        expect(
          () => IdentityVault.sealV2(
            identity: ReviewIdentity.generate(),
            passphrase: 'ein-langes-geheimnis',
            memoryKiB: bad['memoryKiB'] ?? IdentityVault.minArgonMemoryKiB,
            iterations: bad['iterations'] ?? 1,
            lanes: bad['lanes'] ?? 1,
          ),
          throwsA(isA<VaultException>()),
        );
      }
    });

    test('merkt sich Sicherungsstand und veraltete Sicherung', () {
      final blob = IdentityVault.sealV2(
        identity: ReviewIdentity.generate(),
        passphrase: 'ein-langes-geheimnis',
        memoryKiB: IdentityVault.minArgonMemoryKiB,
        iterations: 1,
      );
      expect(IdentityVault.backedUpAtOf(blob), isNull);
      expect(IdentityVault.backupStaleOf(blob), isFalse);

      blob['backedUpAt'] = '2026-12-08T10:00:00.000Z';
      blob['backupStale'] = true;
      expect(IdentityVault.backedUpAtOf(blob), DateTime.utc(2026, 12, 8, 10));
      expect(IdentityVault.backupStaleOf(blob), isTrue);
      // Metadaten außerhalb der AAD ändern das Öffnen nicht.
      expect(IdentityVault.open(blob, 'ein-langes-geheimnis').fingerprint,
          isNotEmpty);
    });

    test('isWellFormed prüft die Pflichtfelder', () {
      final v2 = IdentityVault.sealV2(
        identity: ReviewIdentity.generate(),
        passphrase: 'ein-langes-geheimnis',
        memoryKiB: IdentityVault.minArgonMemoryKiB,
        iterations: 1,
      );
      expect(IdentityVault.isWellFormed(v2), isTrue);
      expect(
        IdentityVault.isWellFormed(
          <String, dynamic>{...v2}..remove('key'),
        ),
        isFalse,
      );
      expect(
        IdentityVault.isWellFormed(<String, dynamic>{'v': 2, 'kid': 'x'}),
        isFalse,
      );
      final v1 = IdentityVault.seal(
        identity: ReviewIdentity.generate(),
        passphrase: 'ein-langes-geheimnis',
        iterations: IdentityVault.minIterations,
      );
      expect(IdentityVault.isWellFormed(v1), isTrue);
    });

    test('verweigert die falsche Passphrase', () {
      final blob = IdentityVault.seal(
        identity: ReviewIdentity.generate(),
        passphrase: 'ein-langes-geheimnis',
        iterations: IdentityVault.minIterations,
      );
      try {
        IdentityVault.open(blob, 'falsch');
        fail('Die falsche Passphrase wurde akzeptiert.');
      } on VaultException catch (error) {
        expect(error.wrongPassphrase, isTrue);
      }
    });

    test('verweigert eine leere Passphrase', () {
      expect(
        () => IdentityVault.seal(
          identity: ReviewIdentity.generate(),
          passphrase: '',
        ),
        throwsA(isA<VaultException>()),
      );
    });

    test('verlangt die Mindestlänge der Passphrase', () {
      expect(
        () => IdentityVault.seal(
          identity: ReviewIdentity.generate(),
          passphrase: 'x' * (IdentityVault.minPassphraseLength - 1),
        ),
        throwsA(isA<VaultException>()),
      );
      IdentityVault.seal(
        identity: ReviewIdentity.generate(),
        passphrase: 'x' * IdentityVault.minPassphraseLength,
      );
    });

    test('weist unsinnige Rundenzahlen einer Fremddatei zurück', () {
      final blob = IdentityVault.seal(
        identity: ReviewIdentity.generate(),
        passphrase: 'ein-langes-geheimnis',
        iterations: IdentityVault.minIterations,
      );

      for (final bad in <Object>[
        0,
        IdentityVault.minIterations - 1,
        IdentityVault.maxIterations + 1,
        'viele',
      ]) {
        final broken = <String, dynamic>{...blob, 'iter': bad};
        expect(
          () => IdentityVault.open(broken, 'ein-langes-geheimnis'),
          throwsA(
            isA<VaultException>().having(
              (e) => e.message,
              'message',
              isNot(contains('Passphrase')),
            ),
          ),
          reason: 'iter=$bad darf nicht als falsche Passphrase gelten',
        );
      }
    });

    test('bricht ab, wenn der kid nicht zum Schlüssel dahinter passt', () {
      final identity = ReviewIdentity.generate();
      final other = ReviewIdentity.generate();
      final blob = IdentityVault.seal(
        identity: identity,
        passphrase: 'ein-langes-geheimnis',
        iterations: IdentityVault.minIterations,
      );

      // `kid` liegt neben dem Chiffrat und ist nicht mitgeschützt: genau
      // dieser Fall muss auffallen.
      final broken = <String, dynamic>{...blob, 'kid': other.publicKeyPem};
      try {
        IdentityVault.open(broken, 'ein-langes-geheimnis');
        fail('Ein vertauschter kid muss auffallen');
      } on VaultException catch (error) {
        expect(error.message, contains('passt nicht'));
        expect(error.message, contains(other.fingerprint));
        expect(error.message, contains(identity.fingerprint));
      }
    });

    test('weist einen Skalar außerhalb des gültigen Bereichs zurück', () {
      // d = 0
      expect(() => ReviewIdentity.fromPkcs8(Uint8List(32)), throwsArgumentError);
      // d = 2^256 - 1, also größer als n
      final tooBig = Uint8List(32)..fillRange(0, 32, 0xff);
      expect(() => ReviewIdentity.fromPkcs8(tooBig), throwsArgumentError);
    });

    test('ändert eine Bewertung und nennt die ursprüngliche Kennung', () {
      final identity = ReviewIdentity.generate();
      final jwt = identity.signEdit(
        signature: 'die-kennung',
        rating: 100,
        opinion: ' Doch besser ',
        iat: DateTime.fromMillisecondsSinceEpoch(
          1700000000 * 1000,
          isUtc: true,
        ),
      );

      final payload = _payloadOfJwt(jwt);
      expect(payload['sub'], 'urn:maresi:die-kennung');
      expect(payload['action'], 'edit');
      expect(payload['rating'], 100);
      expect(payload['opinion'], 'Doch besser');
      expect(payload['iat'], 1700000000);

      final parts = jwt.split('.');
      expect(
        _verifies(
          identity.publicKeyPoint,
          utf8.encode('${parts[0]}.${parts[1]}'),
          base64Url.decode(_pad(parts[2])),
        ),
        isTrue,
      );
    });

    test('löscht eine Bewertung ohne Inhalt', () {
      final identity = ReviewIdentity.generate();
      final payload = _payloadOfJwt(
        identity.signDelete(signature: 'die-kennung'),
      );

      expect(payload['sub'], 'urn:maresi:die-kennung');
      expect(payload['action'], 'delete');
      expect(payload.containsKey('rating'), isFalse);
      expect(payload.containsKey('opinion'), isFalse);
      expect(payload.containsKey('metadata'), isFalse);
    });

    test('nimmt Bilder als Adresse mit Alternativtext in die Bewertung', () {
      final identity = ReviewIdentity.generate();
      final payload = _payloadOfJwt(
        identity.signReview(
          subject: 'https://example.com',
          rating: 3,
          images: const [
            ReviewImage(
              src: 'https://files.mangrove.reviews/hash',
              label: 'Eingang',
            ),
          ],
        ),
      );

      expect(payload['images'], [
        {'src': 'https://files.mangrove.reviews/hash', 'label': 'Eingang'},
      ]);
    });

    test('weist lokale Bilder vor dem Signieren ab', () {
      final identity = ReviewIdentity.generate();
      expect(
        () => identity.signReview(
          subject: 'https://example.com',
          rating: 3,
          images: const [
            ReviewImage(src: 'data:image/jpeg;base64,AAAA'),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => identity.signReview(
          subject: 'https://example.com',
          rating: 3,
          images: [
            for (var i = 0; i < ReviewImage.maxCount + 1; i++)
              ReviewImage(src: 'https://files.mangrove.reviews/$i'),
          ],
        ),
        throwsArgumentError,
      );
    });
  });
}

String _pad(String value) {
  final missing = (4 - value.length % 4) % 4;
  return value + '=' * missing;
}

/// Nutzlast eines Testsignatur-Vorgangs, ohne den Rest des JWT zu prüfen.
Map<String, dynamic> _payloadOf(ReviewIdentity identity, {String? nickname}) {
  final jwt = identity.signReview(
    subject: 'https://example.com',
    rating: 3,
    nickname: nickname,
  );
  return _payloadOfJwt(jwt);
}

Map<String, dynamic> _payloadOfJwt(String jwt) {
  final part = jwt.split('.')[1];
  return jsonDecode(utf8.decode(base64Url.decode(_pad(part)))) as Map<String, dynamic>;
}

/// Unabhängige Prüfung: Punkt aus den 65 Byte dekodieren und mit dem
/// ECDSA-Verifier gegen die Signatur halten.
bool _verifies(Uint8List pointBytes, List<int> message, List<int> signature) {
  final domain = ECCurve_secp256r1();
  final point = domain.curve.decodePoint(pointBytes)!;
  final verifier = ECDSASigner(SHA256Digest(), HMac(SHA256Digest(), 64))
    ..init(false, PublicKeyParameter<ECPublicKey>(ECPublicKey(point, domain)));
  final r = _bigInt(signature.sublist(0, 32));
  final s = _bigInt(signature.sublist(32, 64));
  return verifier.verifySignature(
    Uint8List.fromList(message),
    ECSignature(r, s),
  );
}

BigInt _bigInt(List<int> bytes) {
  var value = BigInt.zero;
  for (final b in bytes) {
    value = (value << 8) | BigInt.from(b & 0xff);
  }
  return value;
}
