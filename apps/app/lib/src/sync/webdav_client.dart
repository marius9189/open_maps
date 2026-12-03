import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Was beim WebDAV-Zugriff schiefgegangen ist – getrennt, weil die Oberfläche
/// je Fall etwas anderes sagen muss (Passwort, CORS, Konflikt).
enum WebDavErrorKind {
  auth,
  notFound,
  precondition,
  folderMissing,
  network,
  server,
}

class WebDavException implements Exception {
  WebDavException(this.kind, this.message, {this.statusCode});

  final WebDavErrorKind kind;
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Eine gelesene Sync-Datei samt ETag. Das ETag kommt **aus diesem Lesevorgang**
/// und wird sofort beim Schreiben als `If-Match` benutzt; gespeichert wird es
/// nicht.
class WebDavFile {
  const WebDavFile(this.text, this.etag);

  final String text;
  final String? etag;
}

/// Das wenige WebDAV, das der Sync braucht: GET, PUT, MKCOL.
///
/// Kein SDK, keine PROPFIND-Abfrage: ob die Datei existiert, sagt der GET
/// (404). Welcher Ordner angelegt werden muss, steht in der Adresse.
class WebDavClient {
  WebDavClient(this._client);

  final http.Client _client;

  static const timeout = Duration(seconds: 20);

  /// `null` heißt: die Datei gibt es noch nicht (404).
  Future<WebDavFile?> read(
    Uri url, {
    required String username,
    required String password,
  }) async {
    final response = await _send(
      'GET',
      url,
      username: username,
      password: password,
    );
    if (response.statusCode == 404) return null;
    _check(response, expected: const {200});
    return WebDavFile(response.body, response.headers['etag']);
  }

  /// Schreibt die Datei. [etag] schützt gegen einen parallelen Schreiber: der
  /// Server antwortet mit 412, wenn sich die Datei seit dem Lesen geändert hat.
  /// [create] setzt stattdessen `If-None-Match: *`.
  Future<void> write(
    Uri url,
    String text, {
    required String username,
    required String password,
    String? etag,
    bool create = false,
  }) async {
    final headers = <String, String>{
      'Content-Type': 'application/json; charset=utf-8',
    };
    if (create) {
      headers['If-None-Match'] = '*';
    } else if (etag != null && etag.isNotEmpty) {
      headers['If-Match'] = etag;
    }
    final response = await _send(
      'PUT',
      url,
      username: username,
      password: password,
      headers: headers,
      body: text,
    );
    _check(response, expected: const {200, 201, 204});
  }

  /// Legt den Ordner der Datei an, falls er fehlt. `405` heißt: gibt es schon.
  /// `409` heißt: der **Elternordner** fehlt – den muss der Nutzer anlegen.
  Future<void> ensureFolder(
    Uri url, {
    required String username,
    required String password,
  }) async {
    final folder = url.resolve('.');
    if (folder.path.isEmpty || folder.path == '/') return;
    final response = await _send(
      'MKCOL',
      folder,
      username: username,
      password: password,
    );
    if (response.statusCode == 409) {
      throw WebDavException(
        WebDavErrorKind.folderMissing,
        'Der Ordner ${folder.path} lässt sich nicht anlegen, weil sein '
        'Elternordner fehlt. Bitte den Ordner im WebDAV-Ziel anlegen.',
        statusCode: 409,
      );
    }
    _check(response, expected: const {200, 201, 204, 405});
  }

  Future<http.Response> _send(
    String method,
    Uri url, {
    required String username,
    required String password,
    Map<String, String> headers = const {},
    String? body,
  }) async {
    final request = http.Request(method, url)
      ..headers.addAll(headers)
      ..headers['Authorization'] =
          'Basic ${base64Encode(utf8.encode('$username:$password'))}';
    if (body != null) request.body = body;

    try {
      final streamed = await _client.send(request).timeout(timeout);
      return await http.Response.fromStream(streamed).timeout(timeout);
    } on TimeoutException {
      throw WebDavException(
        WebDavErrorKind.network,
        'Der WebDAV-Server hat nicht innerhalb von '
        '${timeout.inSeconds} Sekunden geantwortet.',
      );
    } catch (error) {
      // Im Browser ist ein gescheiterter Vorflug (CORS) nicht von einem
      // Netzfehler zu unterscheiden: beides kommt als ClientException ohne
      // Status. Die Meldung nennt deshalb beide Möglichkeiten.
      throw WebDavException(
        WebDavErrorKind.network,
        'Der WebDAV-Server ist nicht erreichbar. Im Browser ist meist CORS '
        'die Ursache: Der Server muss PUT, MKCOL und den Authorization-Header '
        'erlauben. Sonst die Adresse prüfen. ($error)',
      );
    }
  }

  void _check(http.Response response, {required Set<int> expected}) {
    if (expected.contains(response.statusCode)) return;
    final status = response.statusCode;
    if (status == 401 || status == 403) {
      throw WebDavException(
        WebDavErrorKind.auth,
        'Der WebDAV-Server hat die Zugangsdaten abgelehnt ($status). Meist '
        'braucht es ein App-Passwort statt des Anmeldepassworts.',
        statusCode: status,
      );
    }
    if (status == 412) {
      throw WebDavException(
        WebDavErrorKind.precondition,
        'Die Sync-Datei wurde inzwischen von einem anderen Gerät geändert.',
        statusCode: status,
      );
    }
    if (status == 404) {
      throw WebDavException(
        WebDavErrorKind.notFound,
        'Die Adresse gibt es auf dem Server nicht.',
        statusCode: status,
      );
    }
    if (status == 409) {
      throw WebDavException(
        WebDavErrorKind.folderMissing,
        'Der Ordner der Sync-Datei fehlt auf dem Server.',
        statusCode: status,
      );
    }
    if (status == 507) {
      throw WebDavException(
        WebDavErrorKind.server,
        'Auf dem WebDAV-Ziel ist kein Platz mehr frei.',
        statusCode: status,
      );
    }
    throw WebDavException(
      WebDavErrorKind.server,
      'Der WebDAV-Server hat mit $status geantwortet.',
      statusCode: status,
    );
  }
}
