import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_maps/src/sync/webdav_client.dart';

void main() {
  final url = Uri.parse('https://cloud.example/dav/open_maps/sync.enc');

  test('liest die Datei samt ETag', () async {
    final client = WebDavClient(MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.headers['authorization'],
          'Basic ${base64Encode(utf8.encode('ada:geheim'))}');
      return http.Response('inhalt', 200, headers: {'etag': '"abc"'});
    }));

    final file = await client.read(url, username: 'ada', password: 'geheim');

    expect(file, isNotNull);
    expect(file!.text, 'inhalt');
    expect(file.etag, '"abc"');
  });

  test('404 heißt: die Datei gibt es noch nicht', () async {
    final client = WebDavClient(MockClient((_) async => http.Response('', 404)));
    expect(
      await client.read(url, username: 'ada', password: 'geheim'),
      isNull,
    );
  });

  test('401 wird als Zugangsproblem gemeldet', () async {
    final client = WebDavClient(MockClient((_) async => http.Response('', 401)));
    expect(
      () => client.read(url, username: 'ada', password: 'geheim'),
      throwsA(
        isA<WebDavException>()
            .having((e) => e.kind, 'kind', WebDavErrorKind.auth),
      ),
    );
  });

  test('PUT schickt If-Match und meldet 412 als Konflikt', () async {
    late http.Request seen;
    final client = WebDavClient(MockClient((request) async {
      seen = request;
      return http.Response('', 412);
    }));

    await expectLater(
      client.write(url, 'neu',
          username: 'ada', password: 'geheim', etag: '"alt"'),
      throwsA(
        isA<WebDavException>()
            .having((e) => e.kind, 'kind', WebDavErrorKind.precondition),
      ),
    );
    expect(seen.headers['If-Match'], '"alt"');
    expect(seen.headers['Content-Type'], contains('application/json'));
    expect(seen.body, 'neu');
  });

  test('Anlegen schickt If-None-Match', () async {
    late http.Request seen;
    final client = WebDavClient(MockClient((request) async {
      seen = request;
      return http.Response('', 201);
    }));

    await client.write(url, 'neu',
        username: 'ada', password: 'geheim', create: true);

    expect(seen.headers['If-None-Match'], '*');
    expect(seen.headers.containsKey('If-Match'), isFalse);
  });

  test('MKCOL: 405 heißt, der Ordner ist schon da', () async {
    final client = WebDavClient(MockClient((request) async {
      expect(request.method, 'MKCOL');
      expect(request.url.path, '/dav/open_maps/');
      return http.Response('', 405);
    }));
    await client.ensureFolder(url, username: 'ada', password: 'geheim');
  });

  test('MKCOL: 409 heißt, der Elternordner fehlt', () async {
    final client = WebDavClient(MockClient((_) async => http.Response('', 409)));
    expect(
      () => client.ensureFolder(url, username: 'ada', password: 'geheim'),
      throwsA(
        isA<WebDavException>()
            .having((e) => e.kind, 'kind', WebDavErrorKind.folderMissing),
      ),
    );
  });

  test('ein Netzfehler nennt CORS als häufigste Ursache', () async {
    final client = WebDavClient(MockClient((_) async {
      throw http.ClientException('XMLHttpRequest error');
    }));
    expect(
      () => client.read(url, username: 'ada', password: 'geheim'),
      throwsA(
        isA<WebDavException>()
            .having((e) => e.kind, 'kind', WebDavErrorKind.network)
            .having((e) => e.message, 'message', contains('CORS')),
      ),
    );
  });
}
