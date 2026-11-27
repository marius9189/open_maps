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

/// AES-256-GCM mit 96-Bit-IV und 128-Bit-Tag.
///
/// Die eine Stelle für Chiffrat und Prüfsumme: die Identität (Passphrase →
/// Schlüssel) und der Datenexport nutzen sie ebenso wie später der WebDAV-Sync
/// (Schlüssel aus der Identität). Nur der Umschlag unterscheidet sich.
class SecretBox {
  const SecretBox._();

  static const keyLength = 32;
  static const ivLength = 12;

  static Uint8List seal({
    required Uint8List key,
    required Uint8List iv,
    required List<int> plain,
  }) {
    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        true,
        AEADParameters(KeyParameter(key), 128, iv, Uint8List(0)),
      );
    return cipher.process(Uint8List.fromList(plain));
  }

  /// Wirft bei falschem Schlüssel, verändertem Inhalt oder gekürztem Chiffrat.
  static Uint8List open({
    required Uint8List key,
    required Uint8List iv,
    required Uint8List sealed,
  }) {
    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        false,
        AEADParameters(KeyParameter(key), 128, iv, Uint8List(0)),
      );
    return cipher.process(sealed);
  }
}

/// Passphrase → 256-Bit-Schlüssel (PBKDF2-HMAC-SHA256).
///
/// Dieselben Grenzen für Identität und Export: zu wenige Runden sind kein
/// Schutz, zu viele lassen sich nicht mehr abbrechen.
class PassphraseCipher {
  const PassphraseCipher._();

  static const minPassphraseLength = 16;
  static const defaultIterations = 150000;
  static const minIterations = 10000;
  static const maxIterations = 5000000;

  static Uint8List deriveKey(
    String passphrase,
    List<int> salt,
    int iterations,
  ) {
    final pbkdf2 = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
      ..init(Pbkdf2Parameters(Uint8List.fromList(salt), iterations, 32));
    return pbkdf2.process(Uint8List.fromList(utf8.encode(passphrase)));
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
