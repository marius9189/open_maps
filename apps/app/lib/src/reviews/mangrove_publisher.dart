import 'package:http/http.dart' as http;
import 'package:open_maps_core/open_maps_core.dart';

import '../config/services.dart';
import 'mangrove_reviews.dart';

/// Veröffentlicht eine Bewertung bei Mangrove. Das ist die zweite Hälfte der
/// Naht aus dem Plan: derselbe [ReviewDraft] wie beim lokalen Speichern, nur
/// signiert – und zwar mit einem Schlüssel, den das Gerät hält.
class MangrovePublisher implements ReviewPublisher {
  MangrovePublisher({
    required ReviewIdentity identity,
    String? nickname,
    String? clientId,
    http.Client? client,
    Services? services,
    this.timeout = const Duration(seconds: 15),
  })  : _identity = identity,
        services = services ?? Services(),
        _nickname = nickname,
        _client = client ?? http.Client(),
        _clientId = clientId;

  final ReviewIdentity _identity;
  final String? _nickname;
  final http.Client _client;
  final String? _clientId;
  final Services services;
  final Duration timeout;

  /// Die App, die geschrieben hat: nur die Herkunft, ohne Pfad und Abfrage.
  /// Ohne Registrierung bei einer Stelle – Mangrove benennt die App dann über
  /// den Host.
  static String? originClientId() {
    final base = Uri.base;
    if (base.scheme != 'http' && base.scheme != 'https') return null;
    return base.origin;
  }

  /// Die Kennung einer Bewertung ist der dritte Teil ihres JWT; Mangrove
  /// benennt sie damit in `urn:maresi:`.
  static String signatureOf(String jwt) => jwt.split('.').last;

  @override
  Future<void> publish(ReviewDraft draft) => submit(draft);

  /// Veröffentlicht und gibt die Kennung der neuen Bewertung zurück – die
  /// braucht die App, um sie später zu ändern oder zu löschen.
  Future<String> submit(ReviewDraft draft) async {
    final jwt = _identity.signReview(
      subject: draft.subject,
      rating: starsToRating(draft.rating),
      opinion: draft.opinion,
      images: draft.images,
      nickname: _nickname,
      iat: draft.createdAt,
      clientId: _clientId,
    );
    await _send(jwt);
    return signatureOf(jwt);
  }

  /// Ändert eine bestehende Bewertung. [signature] bleibt die Kennung der
  /// ursprünglichen Bewertung, auch nach mehreren Änderungen.
  Future<void> edit({
    required String signature,
    required ReviewDraft draft,
  }) async {
    final jwt = _identity.signEdit(
      signature: signature,
      rating: starsToRating(draft.rating),
      opinion: draft.opinion,
      images: draft.images,
      nickname: _nickname,
      iat: draft.createdAt,
      clientId: _clientId,
    );
    await _send(jwt);
  }

  /// Löscht eine bestehende Bewertung. Nur derselbe Schlüssel darf das.
  Future<void> delete(String signature) async {
    final jwt = _identity.signDelete(signature: signature);
    await _send(jwt);
  }

  Future<void> _send(String jwt) async {
    // Der JWT geht als reiner Text im Body: damit ist die Anfrage eine
    // „simple request" ohne CORS-Preflight, und der Browser schickt sie ohne
    // Umweg über einen Proxy.
    final response = await _client
        .post(services.mangrove('/submit'), body: jwt)
        .timeout(timeout);

    if (response.statusCode != 200) {
      final reason = response.body.trim();
      throw MangroveException(
        'Mangrove antwortet mit ${response.statusCode}'
        '${reason.isEmpty ? '' : ': $reason'}',
      );
    }
  }
}
