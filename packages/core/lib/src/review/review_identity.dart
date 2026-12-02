import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/api.dart';
import 'package:pointycastle/digests/sha256.dart';
import 'package:pointycastle/ecc/api.dart';
import 'package:pointycastle/ecc/curves/secp256r1.dart';
import 'package:pointycastle/macs/hmac.dart';
import 'package:pointycastle/random/fortuna_random.dart';
import 'package:pointycastle/signers/ecdsa_signer.dart';

import '../model/review.dart';
import '../model/review_image.dart';

/// Ein Signaturschlüssel für Mangrove-Bewertungen: ES256, also ECDSA über
/// P-256 mit SHA-256. Der private Teil signiert, der öffentliche steht als
/// SPKI-PEM im `kid`-Feld des JWT.
///
/// Reines Dart (pointycastle). Damit arbeitet derselbe Schlüssel im Browser,
/// im Test und später auf Android – ohne die WebCrypto-Eigenheiten, unter
/// denen nicht exportierbare `CryptoKey`-Objekte in IndexedDB leiden.
class ReviewIdentity {
  ReviewIdentity._(this._d);

  final BigInt _d;

  static final ECDomainParameters _domain = ECCurve_secp256r1();

  /// Neuer Schlüssel aus kryptografisch sicherem Zufall.
  factory ReviewIdentity.generate() {
    final seed = Uint8List(32);
    final secure = Random.secure();
    for (var i = 0; i < seed.length; i++) {
      seed[i] = secure.nextInt(256);
    }
    final random = FortunaRandom()..seed(KeyParameter(seed));

    BigInt d;
    do {
      d = random.nextBigInteger(_domain.n.bitLength);
    } while (d == BigInt.zero || d >= _domain.n);
    return ReviewIdentity._(d);
  }

  /// Nimmt PKCS#8 (138 Byte, wie [toPkcs8] schreibt) oder den rohen
  /// 32-Byte-Skalar. Der öffentliche Punkt wird immer berechnet, nicht
  /// gelesen – so kann keine Hälfte des Containers zur anderen passen.
  factory ReviewIdentity.fromPkcs8(List<int> der) {
    final BigInt d;
    if (der.length == 32) {
      d = _bigInt(der);
    } else if (der.length == _pkcs8Length) {
      // Kopf und Rumpf prüfen: sonst läse jeder beliebige 138-Byte-Block als
      // Schlüssel, und ein beschädigter Container ergäbe still einen falschen.
      if (!_matchesAt(der, 0, _pkcs8Prefix) ||
          !_matchesAt(der, _pkcs8KeyOffset + 32, _pkcs8Suffix)) {
        throw ArgumentError(
          'Kein P-256-PKCS#8-Schlüssel (Kopf oder Rumpf passt nicht)',
        );
      }
      d = _bigInt(der.sublist(_pkcs8KeyOffset, _pkcs8KeyOffset + 32));
    } else {
      throw ArgumentError(
        'Kein P-256-PKCS#8-Schlüssel (${der.length} Byte; 138 oder 32 erwartet)',
      );
    }
    // 0 < d < n. Sonst ist der öffentliche Punkt das Unendliche und jede
    // daraus gebaute Signatur ungültig.
    if (d <= BigInt.zero || d >= _domain.n) {
      throw ArgumentError(
        'Der private Skalar liegt außerhalb des gültigen Bereichs',
      );
    }
    return ReviewIdentity._(d);
  }

  ECPoint get _point => (_domain.G * _d)!;

  /// Unkomprimierter Punkt, 65 Byte: 0x04 ‖ X ‖ Y.
  Uint8List get publicKeyPoint => _point.getEncoded(false);

  /// PKCS#8 DER, 138 Byte – OpenSSL, WebCrypto und der JS-Import lesen ihn.
  Uint8List toPkcs8() {
    final out = Uint8List(_pkcs8Length);
    out.setRange(0, _pkcs8KeyOffset, _pkcs8Prefix);
    out.setRange(_pkcs8KeyOffset, _pkcs8KeyOffset + 32, _bigIntBytes(_d, 32));
    out.setRange(_pkcs8KeyOffset + 32, _pkcs8SuffixEnd, _pkcs8Suffix);
    out.setRange(_pkcs8SuffixEnd, _pkcs8Length, publicKeyPoint);
    return out;
  }

  /// SPKI DER, 91 Byte: fester P-256-Kopf plus der Punkt.
  Uint8List get publicKeyDer {
    final out = Uint8List(_spkiLength);
    out.setRange(0, _spkiPrefix.length, _spkiPrefix);
    out.setRange(_spkiPrefix.length, _spkiLength, publicKeyPoint);
    return out;
  }

  /// Kurze Kennung des öffentlichen Schlüssels, damit sich zwei Identitäten
  /// auseinanderhalten lassen: die ersten 8 Byte des SHA-256 über den SPKI,
  /// in Vierergruppen. Reicht zum Vergleichen, verrät nichts.
  String get fingerprint => fingerprintOfDer(publicKeyDer);

  /// Dieselbe Kennung, wenn nur der PEM vorliegt – etwa der `kid` aus dem
  /// Umschlag, während der Schlüssel noch gesperrt ist.
  static String fingerprintOfPem(String pem) {
    const header = '-----BEGIN PUBLIC KEY-----';
    const footer = '-----END PUBLIC KEY-----';
    final start = pem.indexOf(header);
    final end = pem.indexOf(footer);
    if (start < 0 || end < start) {
      throw ArgumentError.value(pem, 'pem', 'kein öffentlicher Schlüssel');
    }
    final body =
        pem.substring(start + header.length, end).replaceAll(RegExp(r'\s'), '');
    return fingerprintOfDer(base64.decode(body));
  }

  static String fingerprintOfDer(Uint8List der) {
    final hash = SHA256Digest().process(der);
    final hex = hash
        .sublist(0, 8)
        .map((byte) => byte.toRadixString(16).padLeft(2, '0').toUpperCase())
        .join();
    return '${hex.substring(0, 4)} ${hex.substring(4, 8)} '
        '${hex.substring(8, 12)} ${hex.substring(12, 16)}';
  }

  /// Der öffentliche Schlüssel als JWK-Text. Der Standard verlangt ihn im
  /// Header (`jwk`, MUST, mit `key_ops: ["verify"]`), zusätzlich zum `kid`.
  String get jwkJson {
    final point = publicKeyPoint;
    return jsonEncode(<String, dynamic>{
      'crv': 'P-256',
      'ext': true,
      'key_ops': <String>['verify'],
      'kty': 'EC',
      'x': _b64Url(point.sublist(1, 33)),
      'y': _b64Url(point.sublist(33, 65)),
    });
  }

  /// Genau das, was Mangrove im `kid`-Feld erwartet: der Einzeiler, den die
  /// Referenzbibliothek ausdrücklich ohne Zeilenumbrüche schreibt.
  String get publicKeyPem =>
      '-----BEGIN PUBLIC KEY-----${base64.encode(publicKeyDer)}'
      '-----END PUBLIC KEY-----';

  /// Zeichen, die Mangrove im `opinion`-Feld annimmt. Dieselbe Grenze gilt
  /// schon für die Notiz in der App, siehe [maxReviewTextLength].
  static const maxOpinionLength = maxReviewTextLength;

  /// Zeichen, die Mangrove im `nickname`-Feld annimmt.
  static const maxNicknameLength = 50;

  /// Baut die signierte Bewertung als JWT.
  ///
  /// [rating] ist die Mangrove-Skala von 0 bis 100, siehe `starsToRating`.
  /// [subject] ist die Geo-URI des Ortes; [clientId] benennt die App, die
  /// geschrieben hat (die Herkunft, ohne Pfad). [nickname] ist der Name, der
  /// öffentlich an der Bewertung steht.
  String signReview({
    required String subject,
    required int rating,
    String? opinion,
    List<ReviewImage> images = const [],
    String? nickname,
    DateTime? iat,
    String? clientId,
  }) {
    _checkRating(rating);
    return _signClaim(
      sub: subject,
      rating: rating,
      opinion: _checkedOpinion(opinion),
      images: _checkedImages(images),
      nickname: _checkedNickname(nickname),
      iat: iat,
      clientId: clientId,
    );
  }

  /// Ändert eine bestehende Bewertung. [signature] ist der dritte Teil des JWT
  /// der **ursprünglichen** Bewertung – jede Fassung nennt die ursprüngliche,
  /// nie eine frühere Bearbeitung.
  String signEdit({
    required String signature,
    required int rating,
    String? opinion,
    List<ReviewImage> images = const [],
    String? nickname,
    DateTime? iat,
    String? clientId,
  }) {
    _checkRating(rating);
    return _signClaim(
      sub: maresiSubject(signature),
      rating: rating,
      opinion: _checkedOpinion(opinion),
      images: _checkedImages(images),
      nickname: _checkedNickname(nickname),
      action: 'edit',
      iat: iat,
      clientId: clientId,
    );
  }

  /// Löscht eine bestehende Bewertung bei Mangrove. Nur derselbe Schlüssel
  /// darf das, und der Eintrag bleibt gelöscht: ein zweites Einreichen
  /// derselben Bewertung wird abgelehnt.
  String signDelete({required String signature, DateTime? iat}) => _signClaim(
        sub: maresiSubject(signature),
        action: 'delete',
        iat: iat,
        withMetadata: false,
      );

  /// Das Subjekt einer Aktion: Mangrove verlangt `urn:maresi:` mit der Kennung
  /// der ursprünglichen Bewertung.
  static String maresiSubject(String signature) => 'urn:maresi:$signature';

  static void _checkRating(int rating) {
    if (rating < 0 || rating > 100) {
      throw ArgumentError.value(rating, 'rating', 'muss zwischen 0 und 100 liegen');
    }
  }

  static String? _checkedOpinion(String? opinion) {
    final text = opinion?.trim();
    if (text != null && text.length > maxOpinionLength) {
      throw ArgumentError.value(
        text.length,
        'opinion',
        'Mangrove nimmt höchstens $maxOpinionLength Zeichen',
      );
    }
    return text;
  }

  /// Mangrove nimmt nur öffentlich erreichbare Adressen an. Lokale Bilder
  /// müssen vor dem Signieren hochgeladen sein; ein `data:`-URI würde sonst
  /// ungeprüft in der Bewertung landen.
  static List<ReviewImage> _checkedImages(List<ReviewImage> images) {
    if (images.length > ReviewImage.maxCount) {
      throw ArgumentError.value(
        images.length,
        'images',
        'Mangrove nimmt höchstens ${ReviewImage.maxCount} Bilder',
      );
    }
    final checked = <ReviewImage>[];
    for (final image in images) {
      final src = image.src.trim();
      if (!src.startsWith('http://') && !src.startsWith('https://')) {
        throw ArgumentError.value(
          src,
          'images',
          'Bilder brauchen eine öffentliche Adresse',
        );
      }
      final label = image.label?.trim();
      if (label != null && label.length > ReviewImage.maxLabelLength) {
        throw ArgumentError.value(
          label.length,
          'images',
          'Der Alternativtext darf höchstens '
              '${ReviewImage.maxLabelLength} Zeichen haben',
        );
      }
      checked.add(ReviewImage(
        src: src,
        label: label == null || label.isEmpty ? null : label,
      ));
    }
    return checked;
  }

  static String? _checkedNickname(String? nickname) {
    final name = nickname?.trim();
    if (name != null && name.length > maxNicknameLength) {
      throw ArgumentError.value(
        name.length,
        'nickname',
        'Mangrove nimmt höchstens $maxNicknameLength Zeichen',
      );
    }
    return name;
  }

  /// Der gemeinsame Weg: Claims bauen, Kopf bauen, signieren.
  String _signClaim({
    required String sub,
    int? rating,
    String? opinion,
    List<ReviewImage> images = const [],
    String? nickname,
    String? action,
    DateTime? iat,
    String? clientId,
    bool withMetadata = true,
  }) {
    final issued = (iat ?? DateTime.now().toUtc()).toUtc();

    final payload = <String, dynamic>{
      'iat': issued.millisecondsSinceEpoch ~/ 1000,
      'sub': sub,
      if (rating != null) 'rating': rating,
      if (opinion != null && opinion.isNotEmpty) 'opinion': opinion,
      if (images.isNotEmpty)
        'images': [for (final image in images) image.toJson()],
      if (action != null) 'action': action,
      if (withMetadata)
        'metadata': <String, dynamic>{
          // Was der Zustimmungsdialog nennt, steht auch in der Bewertung.
          // Ohne Angabe gälte dieselbe Lizenz, aber so ist es nachlesbar.
          'license': 'CC-BY-SA-4.0',
          if (nickname != null && nickname.isNotEmpty) 'nickname': nickname,
          if (clientId != null && clientId.isNotEmpty) 'client_id': clientId,
        },
    };
    final header = <String, dynamic>{
      'alg': 'ES256',
      'typ': 'JWT',
      'kid': publicKeyPem,
      // Mangrove liest `jwk` als JSON-String; als Objekt antwortet der Server
      // mit „Incorrect JWT: invalid type: map, expected a string". RFC 7515
      // lässt beides zu, die API schreibt die String-Form.
      'jwk': jwkJson,
    };

    final signingInput =
        '${_b64Url(utf8.encode(jsonEncode(header)))}'
        '.${_b64Url(utf8.encode(jsonEncode(payload)))}';
    final signature = _sign(utf8.encode(signingInput));
    return '$signingInput.${_b64Url(signature)}';
  }

  Uint8List _sign(List<int> signingInput) {
    final signer = ECDSASigner(SHA256Digest(), HMac(SHA256Digest(), 64));
    signer.init(true, PrivateKeyParameter<ECPrivateKey>(ECPrivateKey(_d, _domain)));
    final raw = signer.generateSignature(Uint8List.fromList(signingInput))
        as ECSignature;
    // s auf die untere Hälfte bringen: dieselbe Signatur, aber nicht mehr
    // veränderbar (Malleabilität), und strenge Prüfer akzeptieren sie.
    final sig = raw.normalize(_domain);
    final out = Uint8List(64);
    out.setRange(0, 32, _bigIntBytes(sig.r, 32));
    out.setRange(32, 64, _bigIntBytes(sig.s, 32));
    return out;
  }
}

/// base64url ohne Auffüllzeichen, wie JWS es verlangt.
String _b64Url(List<int> bytes) =>
    base64Url.encode(bytes).replaceAll('=', '');

/// BigInt → feste Bytebreite, vorne mit Nullen aufgefüllt.
Uint8List _bigIntBytes(BigInt value, int length) {
  final out = Uint8List(length);
  for (var i = length - 1; i >= 0; i--) {
    out[i] = (value & BigInt.from(0xff)).toInt();
    value = value >> 8;
  }
  if (value != BigInt.zero) {
    throw StateError('Zahl passt nicht in $length Byte');
  }
  return out;
}

BigInt _bigInt(List<int> bytes) {
  var value = BigInt.zero;
  for (final b in bytes) {
    value = (value << 8) | BigInt.from(b & 0xff);
  }
  return value;
}

// SPKI für P-256: SEQUENCE(AlgorithmIdentifier(ecPublicKey, prime256v1),
// BIT STRING 0x00 ‖ 0x04 ‖ X ‖ Y). 26 Byte Kopf, dann der 65-Byte-Punkt.
const _spkiPrefix = <int>[
  0x30, 0x59, 0x30, 0x13, 0x06, 0x07, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x02,
  0x01, 0x06, 0x08, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x03, 0x01, 0x07, 0x03,
  0x42, 0x00,
];
const _spkiLength = 91;

// PKCS#8 für P-256: Version, AlgorithmIdentifier, OCTET STRING um
// ECPrivateKey(skalar, [1] öffentlicher Punkt). 36 Byte Kopf, dann der
// Skalar, dann 5 Byte Rumpf, dann der Punkt.
const _pkcs8Prefix = <int>[
  0x30, 0x81, 0x87, 0x02, 0x01, 0x00, 0x30, 0x13, 0x06, 0x07, 0x2a, 0x86,
  0x48, 0xce, 0x3d, 0x02, 0x01, 0x06, 0x08, 0x2a, 0x86, 0x48, 0xce, 0x3d,
  0x03, 0x01, 0x07, 0x04, 0x6d, 0x30, 0x6b, 0x02, 0x01, 0x01, 0x04, 0x20,
];
const _pkcs8Suffix = <int>[0xa1, 0x44, 0x03, 0x42, 0x00];
const _pkcs8KeyOffset = 36;
const _pkcs8SuffixEnd = 73; // 36 Kopf + 32 Skalar + 5 Byte Rumpf
const _pkcs8Length = 138;

/// Ob [pattern] an [offset] in [bytes] steht.
bool _matchesAt(List<int> bytes, int offset, List<int> pattern) {
  if (offset < 0 || offset + pattern.length > bytes.length) return false;
  for (var i = 0; i < pattern.length; i++) {
    if (bytes[offset + i] != pattern[i]) return false;
  }
  return true;
}