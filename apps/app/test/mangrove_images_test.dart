import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_maps/src/reviews/mangrove_images.dart';
import 'package:open_maps/src/reviews/mangrove_reviews.dart';
import 'package:open_maps_core/open_maps_core.dart';

void main() {
  test(
    'lädt lokale Bilder hoch und lässt öffentliche Adressen stehen',
    () async {
      late http.Request sent;
      final client = MockClient((request) async {
        sent = request;
        return http.Response('["abc_DEF-123"]', 200);
      });

      final images = await MangroveImageUploader(client: client)
          .uploadAll(const [
            ReviewImage(src: 'data:image/jpeg;base64,AAAA'),
            ReviewImage(src: 'https://files.mangrove.reviews/schon-da'),
          ]);

      expect(sent.method, 'PUT');
      expect(sent.url.toString(), 'https://upload.mangrove.reviews/');
      expect(sent.headers['content-type'], contains('multipart/form-data'));
      expect(utf8.decode(sent.bodyBytes), contains('name="files"'));
      expect(images, const [
        ReviewImage(src: 'https://files.mangrove.reviews/abc_DEF-123'),
        ReviewImage(src: 'https://files.mangrove.reviews/schon-da'),
      ]);
    },
  );

  test('meldet, wenn der Dienst nicht alle Bilder bestätigt', () async {
    final client = MockClient((request) async => http.Response('[]', 200));

    expect(
      () => MangroveImageUploader(client: client)
          .uploadAll(const [ReviewImage(src: 'data:image/jpeg;base64,AAAA')]),
      throwsA(isA<MangroveException>()),
    );
  });

  test('ohne lokale Bilder geht keine Anfrage hinaus', () async {
    var called = false;
    final client = MockClient((request) async {
      called = true;
      return http.Response('[]', 200);
    });

    final images = await MangroveImageUploader(
      client: client,
    ).uploadAll(const [ReviewImage(src: 'https://files.mangrove.reviews/a')]);

    expect(called, isFalse);
    expect(images.single.src, 'https://files.mangrove.reviews/a');
  });
}
