import 'dart:convert';
import 'dart:typed_data';

import 'package:pointycastle/digests/sha256.dart';

import '../crypto/secret_box.dart';

/// PKCE für OAuth 2.0 (RFC 7636), S256.
///
/// Der öffentliche Client kann kein Geheimnis halten; der Schutz ist das
/// Verifier/Challenge-Paar. Es liegt in `packages/core`, weil hier schon die
/// Krypto zu Hause ist und damit Test und Browser dasselbe rechnen.
class Pkce {
  Pkce._();

  /// 32 zufällige Byte, base64url ohne Füllzeichen – die Form, die OSM für
  /// `code_verifier` akzeptiert.
  static String verifier({int bytes = 32}) =>
      base64Url.encode(PassphraseCipher.randomBytes(bytes)).replaceAll('=', '');

  /// `code_challenge` = BASE64URL(SHA-256(ASCII(verifier))), ohne Füllzeichen.
  static String challenge(String verifier) {
    final digest = SHA256Digest().process(
      Uint8List.fromList(ascii.encode(verifier)),
    );
    return base64Url.encode(digest).replaceAll('=', '');
  }
}
