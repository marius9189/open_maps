import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/api.dart';
import 'package:pointycastle/block/aes.dart';
import 'package:pointycastle/block/modes/gcm.dart';
import 'package:pointycastle/digests/sha256.dart';
import 'package:pointycastle/key_derivators/api.dart';
import 'package:pointycastle/key_derivators/argon2.dart';
import 'package:pointycastle/key_derivators/pbkdf2.dart';
import 'package:pointycastle/macs/hmac.dart';

/// AES-256-GCM mit 96-Bit-IV und 128-Bit-Tag.
///
/// Die eine Stelle für Chiffrat und Prüfsumme: die Identität (Passphrase →
/// Schlüssel), der Datenexport und der WebDAV-Sync. Nur der Umschlag
/// unterscheidet sich.
class SecretBox {
  const SecretBox._();

  static const keyLength = 32;
  static const ivLength = 12;

  /// [aad] wird mit authentifiziert, aber nicht mitverschlüsselt. Damit sind
  /// zum Beispiel KDF-Parameter und `kid` an das Chiffrat gebunden.
  static Uint8List seal({
    required Uint8List key,
    required Uint8List iv,
    required List<int> plain,
    List<int> aad = const [],
  }) {
    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        true,
        AEADParameters(KeyParameter(key), 128, iv, Uint8List.fromList(aad)),
      );
    return cipher.process(Uint8List.fromList(plain));
  }

  /// Wirft bei falschem Schlüssel, verändertem Inhalt oder gekürztem Chiffrat.
  static Uint8List open({
    required Uint8List key,
    required Uint8List iv,
    required Uint8List sealed,
    List<int> aad = const [],
  }) {
    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        false,
        AEADParameters(KeyParameter(key), 128, iv, Uint8List.fromList(aad)),
      );
    return cipher.process(sealed);
  }
}

/// Passphrase → 256-Bit-Schlüssel.
///
/// Zwei Verfahren, beide mit eigenen Grenzen:
/// - `v: 1` PBKDF2-HMAC-SHA256, nur noch lesend und für alte Sicherungen.
/// - `v: 2` Argon2id, speicherhart und der heutige Stand.
class PassphraseCipher {
  const PassphraseCipher._();

  static const minPassphraseLength = 16;

  /// PBKDF2 (v1). 150 000 Runden bleiben für alte Umschläge lesbar; neue
  /// Identitäten bekommen Argon2id.
  static const defaultIterations = 150000;
  static const minIterations = 10000;
  static const maxIterations = 5000000;

  /// Argon2id (v2). 32 MiB und drei Durchläufe sind auf Handy und Desktop
  /// spürbar, aber tragbar; die Parameter stehen im Umschlag.
  static const argonMemoryKiB = 32 * 1024;
  static const argonIterations = 3;
  static const argonLanes = 1;
  static const minArgonMemoryKiB = 8 * 1024;
  static const maxArgonMemoryKiB = 256 * 1024;
  static const minArgonIterations = 1;
  static const maxArgonIterations = 10;
  static const maxArgonLanes = 4;

  static Uint8List deriveKey(
    String passphrase,
    List<int> salt,
    int iterations,
  ) {
    final pbkdf2 = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
      ..init(Pbkdf2Parameters(Uint8List.fromList(salt), iterations, 32));
    return pbkdf2.process(Uint8List.fromList(utf8.encode(passphrase)));
  }

  static Uint8List deriveKeyArgon2(
    String passphrase,
    List<int> salt, {
    int memoryKiB = argonMemoryKiB,
    int iterations = argonIterations,
    int lanes = argonLanes,
  }) {
    final argon2 = Argon2BytesGenerator()
      ..init(
        Argon2Parameters(
          Argon2Parameters.ARGON2_id,
          Uint8List.fromList(salt),
          desiredKeyLength: 32,
          iterations: iterations,
          memory: memoryKiB,
          lanes: lanes,
          version: Argon2Parameters.ARGON2_VERSION_13,
        ),
      );
    return argon2.process(Uint8List.fromList(utf8.encode(passphrase)));
  }

  /// Zufall aus der Plattform, nicht aus `Random()`.
  static Uint8List randomBytes(int count) {
    final out = Uint8List(count);
    final secure = Random.secure();
    for (var i = 0; i < count; i++) {
      out[i] = secure.nextInt(256);
    }
    return out;
  }
}
