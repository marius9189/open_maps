import 'dart:convert';
import 'dart:typed_data';

import '../crypto/secret_box.dart';
import 'review_identity.dart';

/// Der Signaturschlüssel, so wie er auf dem Gerät liegt: PKCS#8, mit einem
/// Schlüssel aus der Passphrase umhüllt.
///
/// Zwei Umschläge:
/// - `v: 1` PBKDF2-HMAC-SHA256 → AES-256-GCM. Bleibt lesbar, neue
///   Identitäten bekommen `v: 2`.
/// - `v: 2` Argon2id → AES-256-GCM, mit den KDF-Parametern und dem `kid` als
///   zusätzlich authentifizierte Daten (AAD).
///
/// Der äußere Umschlag ist reines JSON, damit dieselbe Datei als
/// `.mangrove-id`-Sicherung dienen kann und der `kid` auch ohne Passphrase
/// lesbar bleibt.
class IdentityVault {
  const IdentityVault._();

  /// Kürzeste Passphrase. Der Umschlag ist die einzige Barriere vor dem
  /// privaten Schlüssel; sie entscheidet damit über den Aufwand eines
  /// Offline-Angriffs auf eine abhanden gekommene Datei.
  static const minPassphraseLength = PassphraseCipher.minPassphraseLength;

  /// 150 000 Runden in reinem Dart sind auf dem Handy spürbar, aber tragbar.
  /// Der Wert steht im Umschlag, spätere Fassungen dürfen ihn erhöhen.
  static const defaultIterations = PassphraseCipher.defaultIterations;

  /// Grenzen für die Rundenzahl aus einer fremden Datei: darunter ist die
  /// Ableitung den Angriff nicht mehr wert, darüber hängt sie unbenutzbar
  /// lange, ohne dass man es abbrechen könnte.
  static const minIterations = PassphraseCipher.minIterations;
  static const maxIterations = PassphraseCipher.maxIterations;

  static const argonMemoryKiB = PassphraseCipher.argonMemoryKiB;
  static const argonIterations = PassphraseCipher.argonIterations;
  static const argonLanes = PassphraseCipher.argonLanes;
  static const minArgonMemoryKiB = PassphraseCipher.minArgonMemoryKiB;
  static const maxArgonMemoryKiB = PassphraseCipher.maxArgonMemoryKiB;
  static const minArgonIterations = PassphraseCipher.minArgonIterations;
  static const maxArgonIterations = PassphraseCipher.maxArgonIterations;
  static const maxArgonLanes = PassphraseCipher.maxArgonLanes;

  /// Neuen `v: 1`-Umschlag für [identity] bauen. Nur noch für alte Wege und
  /// Tests; neue Identitäten laufen über [sealV2].
  static Map<String, dynamic> seal({
    required ReviewIdentity identity,
    required String passphrase,
    int iterations = defaultIterations,
    DateTime? createdAt,
    String? nickname,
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
    final salt = PassphraseCipher.randomBytes(16);
    final iv = PassphraseCipher.randomBytes(SecretBox.ivLength);
    final key = PassphraseCipher.deriveKey(passphrase, salt, iterations);
    final sealed = SecretBox.seal(
      key: key,
      iv: iv,
      plain: identity.toPkcs8(),
    );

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
      if (nickname != null) 'nickname': nickname,
    };
  }

  /// Neuen `v: 2`-Umschlag mit Argon2id bauen. Die Parameter stehen im
  /// Umschlag; [memoryKiB] ist der Speicherbedarf in KiB.
  static Map<String, dynamic> sealV2({
    required ReviewIdentity identity,
    required String passphrase,
    int memoryKiB = argonMemoryKiB,
    int iterations = argonIterations,
    int lanes = argonLanes,
    DateTime? createdAt,
    String? nickname,
  }) {
    if (passphrase.length < minPassphraseLength) {
      throw VaultException(
        'Die Passphrase muss mindestens $minPassphraseLength Zeichen haben.',
      );
    }
    _checkArgon2(memoryKiB, iterations, lanes);
    final salt = PassphraseCipher.randomBytes(16);
    final iv = PassphraseCipher.randomBytes(SecretBox.ivLength);
    final blob = <String, dynamic>{
      'v': 2,
      'kdf': 'argon2id',
      'mem': memoryKiB,
      'iter': iterations,
      'lanes': lanes,
      'salt': base64.encode(salt),
      'iv': base64.encode(iv),
      'kid': identity.publicKeyPem,
      'createdAt':
          (createdAt ?? DateTime.now().toUtc()).toUtc().toIso8601String(),
      if (nickname != null) 'nickname': nickname,
    };
    final key = PassphraseCipher.deriveKeyArgon2(
      passphrase,
      salt,
      memoryKiB: memoryKiB,
      iterations: iterations,
      lanes: lanes,
    );
    final sealed = SecretBox.seal(
      key: key,
      iv: iv,
      plain: identity.toPkcs8(),
      aad: _aad(blob),
    );
    blob['key'] = base64.encode(sealed);
    return blob;
  }

  /// Umschlag öffnen. Wirft [VaultException] und sagt dabei, woran es lag:
  /// falsche Passphrase, unbrauchbare Parameter, beschädigter Inhalt oder ein
  /// `kid`, der nicht zum Schlüssel dahinter passt.
  static ReviewIdentity open(Map<String, dynamic> blob, String passphrase) {
    return switch (blob['v']) {
      1 => _openV1(blob, passphrase),
      2 => _openV2(blob, passphrase),
      final version => throw VaultException(
          'Unbekannte Fassung der Sicherung ($version).',
        ),
    };
  }

  static ReviewIdentity _openV1(
    Map<String, dynamic> blob,
    String passphrase,
  ) {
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

    final key = PassphraseCipher.deriveKey(passphrase, salt, iterations);
    final plain = _openBox(key, iv, sealed);
    return _identityFrom(blob, plain);
  }

  static ReviewIdentity _openV2(
    Map<String, dynamic> blob,
    String passphrase,
  ) {
    if (blob['kdf'] != 'argon2id') {
      throw VaultException('Der Umschlag nennt ein unbekanntes Verfahren.');
    }
    final memoryKiB = blob['mem'];
    final iterations = blob['iter'];
    final lanes = blob['lanes'];
    if (memoryKiB is! int || iterations is! int || lanes is! int) {
      throw VaultException('Der Umschlag nennt keine gültigen Argon2-Parameter.');
    }
    _checkArgon2(memoryKiB, iterations, lanes);
    if (blob['createdAt'] is! String) {
      throw VaultException('Der Umschlag nennt kein Entstehungsdatum.');
    }
    final salt = _decode(blob['salt']);
    final iv = _decode(blob['iv']);
    final sealed = _decode(blob['key']);
    if (salt == null || iv == null || sealed == null) {
      throw VaultException('Der Umschlag ist unvollständig.');
    }
    if (salt.length != 16 || iv.length != 12) {
      throw VaultException('Der Umschlag ist beschädigt.');
    }

    final key = PassphraseCipher.deriveKeyArgon2(
      passphrase,
      salt,
      memoryKiB: memoryKiB,
      iterations: iterations,
      lanes: lanes,
    );
    final plain = _openBox(key, iv, sealed, aad: _aad(blob));
    return _identityFrom(blob, plain);
  }

  /// Der öffentliche Schlüssel aus dem Umschlag – ohne Passphrase lesbar,
  /// damit die App die Identität zeigen kann, bevor sie entsperrt ist.
  static String? kidOf(Map<String, dynamic> blob) {
    final kid = blob['kid'];
    return kid is String ? kid : null;
  }

  /// Der öffentliche Name an der Bewertung. Er ist öffentlich und deshalb
  /// nicht mitverschlüsselt; eine Änderung braucht keine Passphrase.
  static String? nicknameOf(Map<String, dynamic> blob) {
    final value = blob['nickname'];
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Das Entstehungsdatum aus einem Umschlag, für das Neuumschließen.
  static DateTime? createdAtOf(Map<String, dynamic> blob) {
    final raw = blob['createdAt'];
    return raw is String ? DateTime.tryParse(raw)?.toUtc() : null;
  }

  /// Wann diese ID zuletzt als Sicherung geschrieben wurde. `null` heißt:
  /// noch nie.
  static DateTime? backedUpAtOf(Map<String, dynamic> blob) {
    final raw = blob['backedUpAt'];
    return raw is String ? DateTime.tryParse(raw)?.toUtc() : null;
  }

  /// Ob seit der letzten Sicherung die Passphrase geändert wurde. Die alte
  /// Datei bleibt gültig, öffnet aber nur mit der alten Passphrase.
  static bool backupStaleOf(Map<String, dynamic> blob) =>
      blob['backupStale'] == true;

  static bool isVault(Object? json) =>
      json is Map &&
      (json['v'] == 1 || json['v'] == 2) &&
      json['kid'] is String;

  /// Strengere Prüfung für Dateien, die **nicht** geöffnet werden – etwa der
  /// kombinierte Identitäten-Import. `isVault` bleibt bewusst weit, damit alte
  /// `.mangrove-id`-Dateien weiter über `open` geprüft werden können.
  static bool isWellFormed(Object? json) {
    if (json is! Map) return false;
    if (json['kid'] is! String) return false;
    final version = json['v'];
    if (version == 1) {
      return json['kdf'] is String &&
          json['iter'] is int &&
          json['salt'] is String &&
          json['iv'] is String &&
          json['key'] is String;
    }
    if (version == 2) {
      return json['kdf'] == 'argon2id' &&
          json['mem'] is int &&
          json['iter'] is int &&
          json['lanes'] is int &&
          json['salt'] is String &&
          json['iv'] is String &&
          json['key'] is String &&
          json['createdAt'] is String;
    }
    return false;
  }

  static Uint8List _openBox(
    Uint8List key,
    Uint8List iv,
    Uint8List sealed, {
    List<int> aad = const [],
  }) {
    try {
      return SecretBox.open(key: key, iv: iv, sealed: sealed, aad: aad);
    } catch (_) {
      // Nur hier heißt ein Fehlschlag wirklich: falsche Passphrase. Der Tag
      // deckt das ganze Chiffrat ab, eine Kürzung fällt genauso auf.
      throw VaultException(
        'Passphrase stimmt nicht.',
        wrongPassphrase: true,
      );
    }
  }

  static ReviewIdentity _identityFrom(
    Map<String, dynamic> blob,
    Uint8List plain,
  ) {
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

    // `kid` steht neben dem Chiffrat. Bei `v: 2` ist er zusätzlich in der AAD;
    // der Vergleich bleibt trotzdem, damit auch alte Umschläge auffallen.
    final kid = kidOf(blob);
    if (kid == null) {
      throw VaultException('Der Umschlag nennt keinen öffentlichen Schlüssel.');
    }
    final String angegeben;
    try {
      angegeben = ReviewIdentity.fingerprintOfPem(kid);
    } on ArgumentError {
      throw VaultException(
          'Der öffentliche Schlüssel im Umschlag ist unbrauchbar.');
    } on FormatException {
      throw VaultException(
          'Der öffentliche Schlüssel im Umschlag ist unbrauchbar.');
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

  /// Die Felder, die bei `v: 2` an das Chiffrat gebunden sind. `nickname` und
  /// `backedUpAt` gehören bewusst nicht dazu: sie dürfen sich ändern, ohne
  /// dass neu versiegelt werden muss.
  static List<int> _aad(Map<String, dynamic> blob) => utf8.encode(
        [
          'open-maps-identity-vault',
          'v=${blob['v']}',
          'kdf=${blob['kdf']}',
          'mem=${blob['mem']}',
          'iter=${blob['iter']}',
          'lanes=${blob['lanes']}',
          'salt=${blob['salt']}',
          'kid=${blob['kid']}',
          'createdAt=${blob['createdAt']}',
        ].join('\n'),
      );

  static void _checkArgon2(int memoryKiB, int iterations, int lanes) {
    if (memoryKiB < minArgonMemoryKiB || memoryKiB > maxArgonMemoryKiB) {
      throw VaultException(
        'Ungültiger Argon2-Speicher $memoryKiB KiB: erlaubt sind '
        '$minArgonMemoryKiB bis $maxArgonMemoryKiB.',
      );
    }
    if (iterations < minArgonIterations || iterations > maxArgonIterations) {
      throw VaultException(
        'Ungültige Argon2-Rundenzahl $iterations: erlaubt sind '
        '$minArgonIterations bis $maxArgonIterations.',
      );
    }
    if (lanes < 1 || lanes > maxArgonLanes) {
      throw VaultException(
        'Ungültige Argon2-Parallelität $lanes: erlaubt sind 1 bis '
        '$maxArgonLanes.',
      );
    }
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
  VaultException(this.message, {this.wrongPassphrase = false});

  final String message;

  /// Nur bei einer falschen Passphrase – die Oberfläche kann dann gezielt
  /// sagen, *welche* Passphrase nicht passt.
  final bool wrongPassphrase;

  @override
  String toString() => message;
}
