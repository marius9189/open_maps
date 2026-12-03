import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/src/sync/sync_config.dart';

void main() {
  group('SyncConfig.validateUrl', () {
    test('nimmt eine https-Dateiadresse', () {
      expect(
        SyncConfig.validateUrl(
          'https://cloud.example/remote.php/dav/files/me/open_maps/sync.enc',
        ),
        isNull,
      );
    });

    test('lehnt http außerhalb von localhost ab', () {
      expect(
        SyncConfig.validateUrl('http://cloud.example/open_maps/sync.enc'),
        contains('https'),
      );
      expect(
        SyncConfig.validateUrl('http://localhost:8080/open_maps/sync.enc'),
        isNull,
      );
      expect(
        SyncConfig.validateUrl('http://127.0.0.1:8080/sync.enc'),
        isNull,
      );
    });

    test('lehnt Zugangsdaten in der Adresse ab', () {
      expect(
        SyncConfig.validateUrl('https://ada:geheim@cloud.example/sync.enc'),
        contains('Zugangsdaten'),
      );
    });

    test('ein Ordner ist erlaubt und bekommt den Dateinamen', () {
      expect(
        SyncConfig.validateUrl('https://cloud.example/open_maps/'),
        isNull,
      );
      expect(
        SyncConfig.validateUrl('https://cloud.example'),
        isNull,
      );

      expect(
        SyncConfig.looksLikeFolder('https://cloud.example/open_maps/'),
        isTrue,
      );
      expect(
        SyncConfig.looksLikeFolder('https://cloud.example/open_maps'),
        isTrue,
      );
      expect(
        SyncConfig.looksLikeFolder(
          'https://cloud.example/remote.php/dav/files/testOMA',
        ),
        isTrue,
      );
      expect(
        SyncConfig.fileUrlFor('https://cloud.example/open_maps/'),
        'https://cloud.example/open_maps/sync.enc',
      );
      expect(
        SyncConfig.fileUrlFor('https://cloud.example/open_maps'),
        'https://cloud.example/open_maps/sync.enc',
      );
      expect(
        SyncConfig.fileUrlFor('https://cloud.example'),
        'https://cloud.example/sync.enc',
      );
    });

    test('eine Dateiadresse bleibt, wie sie ist', () {
      const url = 'https://cloud.example/open_maps/sync.enc';
      expect(SyncConfig.looksLikeFolder(url), isFalse);
      expect(SyncConfig.fileUrlFor(url), url);
    });

    test('lehnt Abfrage und Raute ab', () {
      expect(
        SyncConfig.validateUrl('https://cloud.example/sync.enc?x=1'),
        contains('Fragezeichen'),
      );
      expect(
        SyncConfig.validateUrl('https://cloud.example/sync.enc#x'),
        contains('Fragezeichen'),
      );
    });
  });

  test('überlebt den Weg durch JSON', () {
    const config = SyncConfig(
      url: 'https://cloud.example/open_maps/sync.enc',
      username: 'ada',
      password: 'geheim',
      includeIdentity: false,
      autoSync: true,
    );

    final restored = SyncConfig.tryFromJson(jsonDecode(jsonEncode(config.toJson())));

    expect(restored, isNotNull);
    expect(restored!.url, config.url);
    expect(restored.username, 'ada');
    expect(restored.password, 'geheim');
    expect(restored.includeIdentity, isFalse);
    expect(restored.autoSync, isTrue);
    expect(restored.isConfigured, isTrue);
  });

  test('unvollständig ist nicht eingerichtet', () {
    expect(const SyncConfig().isConfigured, isFalse);
    expect(
      const SyncConfig(
        url: 'https://cloud.example/sync.enc',
        username: 'ada',
        password: '',
      ).isConfigured,
      isFalse,
    );
  });
}
