import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/api.dart';
import 'package:pointycastle/block/aes.dart';
import 'package:pointycastle/block/modes/gcm.dart';
import 'package:pointycastle/digests/sha256.dart';
import 'package:pointycastle/key_derivators/api.dart';
import 'package:pointycastle/key_derivators/pbkdf2.dart';
import 'package:pointycastle/macs/hmac.dart';

import 'review_identity.dart';

/// Der Signaturschlüssel, so wie er auf dem Gerät liegt: PKCS#8, mit einem
/// Schlüssel aus der Passphrase umhüllt (PBKDF2-HMAC-SHA256 → AES-256-GCM).
///
/// Der äußere Umschlag ist reines JSON, damit dieselbe Datei als
/// `.mangrove-id`-Sicherung dienen kann und der `kid` auch ohne Passphrase
/// lesbar bleibt.
class IdentityVault {
  const IdentityVault._();

  /// Kürzeste Passphrase. Der Umschlag ist die einzige Barriere vor dem
  /// privaten Schlüssel; sie entscheidet damit über den Aufwand eines
  /// Offline-Angriffs auf eine abhanden gekommene Datei.
  static const minPassphraseLength = 16;

  /// 150 000 Runden in reinem Dart sind auf dem Handy spürbar, aber tragbar.
  /// Der Wert steht im Umschlag, spätere Fassungen dürfen ihn erhöhen.
  static const defaultIterations = 150000;

  /// Grenzen für die Rundenzahl aus einer fremden Datei: darunter ist die
  /// Ableitung den Angriff nicht mehr wert, darüber hängt sie unbenutzbar
  /// lange, ohne dass man es abbrechen könnte.
  static const minIterations = 10000;
  static const maxIterations = 5000000;

  /// Neuen Umschlag für [identity] bauen. [createdAt] übernimmt das
  /// Entstehungsdatum beim Neuumschließen einer eingelesenen Sicherung.
  static Map<String, dynamic> seal({
    required ReviewIdentity identity,
    required String passphrase,
    int iterations = defaultIterations,
    DateTime? createdAt,
  }) {
    if (passphrase.length < minPassphraseLength) {
      throw VaultException(
        'Die Passphrase muss mindestens $minPassphraseLength Zeichen haben.',
      );
    }
    // Dieselbe Grenze wie beim Öffnen: sonst entsteht eine Sicherung, die
    // sich nie wieder öffnen lässt.
    if (iterations < minIterations || iterations > maxIterations) {
      throw VaultException(
        'Ungültige Rundenzahl $iterations: erlaubt sind '
        '$minIterations bis $maxIterations.',
      );
    }
    final salt = _randomBytes(16);
    final iv = _randomBytes(12);
    final key = _deriveKey(passphrase, salt, iterations);
    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        true,
        AEADParameters(KeyParameter(key), 128, iv, Uint8List(0)),
      );
    final sealed = cipher.process(Uint8List.fromList(identity.toPkcs8()));

    return <String, dynamic>{
      'v': 1,
      'kdf': 'pbkdf2-hmac-sha256',
      'iter': iterations,
      'salt': base64.encode(salt),
      'iv': base64.encode(iv),
      'key': base64.encode(sealed),
      'kid': identity.publicKeyPem,
      'createdAt':
          (createdAt ?? DateTime.now().toUtc()).toUtc().toIso8601String(),
    };
  }

  /// Umschlag öffnen. Wirft [VaultException] und sagt dabei, woran es lag:
  /// falsche Passphrase, unbrauchbare Runden, beschädigter Inhalt oder ein
  /// `kid`, der nicht zum Schlüssel dahinter passt.
  static ReviewIdentity open(Map<String, dynamic> blob, String passphrase) {
    final version = blob['v'];
    if (version != 1) {
      throw VaultException('Unbekannte Fassung der Sicherung ($version).');
    }
    final iterations = blob['iter'];
    if (iterations is! int) {
      throw VaultException('Der Umschlag nennt keine Rundenzahl.');
    }
    if (iterations < minIterations || iterations > maxIterations) {
      throw VaultException(
        'Der Umschlag verlangt $iterations Runden; erlaubt sind '
        '$minIterations bis $maxIterations.',
      );
    }
    final salt = _decode(blob['salt']);
    final iv = _decode(blob['iv']);
    final sealed = _decode(blob['key']);
    if (salt == null || iv == null || sealed == null) {
      throw VaultException('Der Umschlag ist unvollständig.');
    }
    // Feste Längen: sonst wirft der GCM-Initialisierer einen ArgumentError,
    // der nirgends als VaultException ankommt.
    if (salt.length != 16 || iv.length != 12) {
      throw VaultException('Der Umschlag ist beschädigt.');
    }

    final key = _deriveKey(passphrase, salt, iterations);
    final cipher = GCMBlockCipher(AESEngine())
      ..init(false, AEADParameters(KeyParameter(key), 128, iv, Uint8List(0)));

    final Uint8List plain;
    try {
      plain = cipher.process(sealed);
    } catch (_) {
      // Nur hier heißt ein Fehlschlag wirklich: falsche Passphrase. Der Tag
      // deckt das ganze Chiffrat ab, eine Kürzung fällt genauso auf.
      throw VaultException('Passphrase stimmt nicht.');
    }

    final ReviewIdentity identity;
    try {
      identity = ReviewIdentity.fromPkcs8(plain);
    } on ArgumentError catch (error) {
      // Ab hier ist die Passphrase bewiesen richtig – ein Fehler ist also
      // nicht mehr ihre Schuld, und die Meldung soll das auch nicht sagen.
      throw VaultException(
        'Der Schlüssel im Umschlag ist unbrauchbar: ${error.message}',
      );
    }

    // `kid` steht neben dem Chiffrat und ist damit nicht mitgeschützt. Passt
    // er nicht zum entschlüsselten Schlüssel, ist der Umschlag verdorben oder
    // bearbeitet – dann ist auch die Kennung wertlos.
    final kid = kidOf(blob);
    if (kid == null) {
      throw VaultException('Der Umschlag nennt keinen öffentlichen Schlüssel.');
    }
    final String angegeben;
    try {
      angegeben = ReviewIdentity.fingerprintOfPem(kid);
    } on ArgumentError {
      throw VaultException('Der öffentliche Schlüssel im Umschlag ist unbrauchbar.');
    } on FormatException {
      throw VaultException('Der öffentliche Schlüssel im Umschlag ist unbrauchbar.');
    }
    if (angegeben != identity.fingerprint) {
      throw VaultException(
        'Der Umschlag passt nicht zu seinem Schlüssel: er nennt $angegeben, '
        'der private Teil ergibt ${identity.fingerprint}. Die Datei ist '
        'beschädigt oder verändert.',
      );
    }
    return identity;
  }

  /// Der öffentliche Schlüssel aus dem Umschlag – ohne Passphrase lesbar,
  /// damit die App die Identität zeigen kann, bevor sie entsperrt ist.
  static String? kidOf(Map<String, dynamic> blob) {
    final kid = blob['kid'];
    return kid is String ? kid : null;
  }

  /// Das Entstehungsdatum aus einem Umschlag, für das Neuumschließen.
  static DateTime? createdAtOf(Map<String, dynamic> blob) {
    final raw = blob['createdAt'];
    return raw is String ? DateTime.tryParse(raw)?.toUtc() : null;
  }

  static bool isVault(Object? json) =>
      json is Map && json['v'] == 1 && json['kid'] is String;

  static Uint8List _deriveKey(String passphrase, List<int> salt, int iterations) {
    final pbkdf2 = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
      ..init(Pbkdf2Parameters(Uint8List.fromList(salt), iterations, 32));
    return pbkdf2.process(Uint8List.fromList(utf8.encode(passphrase)));
  }

  static Uint8List _randomBytes(int count) {
    final out = Uint8List(count);
    final secure = Random.secure();
    for (var i = 0; i < count; i++) {
      out[i] = secure.nextInt(256);
    }
    return out;
  }

  static Uint8List? _decode(Object? value) {
    if (value is! String) return null;
    try {
      return base64.decode(value);
    } on FormatException {
      return null;
    }
  }
}

class VaultException implements Exception {
  VaultException(this.message);

  final String message;

  @override
  String toString() => message;
}
