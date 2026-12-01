import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/src/reviews/published_review_store.dart';
import 'package:open_maps/src/reviews/review_identity_store.dart';
import 'package:open_maps/src/storage/settings_store.dart';
import 'package:open_maps_core/open_maps_core.dart';

/// Ablage im Arbeitsspeicher, damit die Tests ohne Browser laufen.
class _MemorySettings implements SettingsStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

Map<String, dynamic> _reviewJson(String subject, {Object? opinion}) => {
  'subject': subject,
  'signature': 'sig-$subject',
  'rating': 4,
  'opinion': opinion,
  'publishedAt': '2026-01-01T00:00:00.000Z',
};

void main() {
  group('PublishedReviewStore', () {
    test(
      'legt eine kaputte Ablage zur Seite, statt sie zu überschreiben',
      () async {
        final settings = _MemorySettings();
        settings.values[PublishedReviewStore.storageKey] = '{"geo:1,2":';
        final store = PublishedReviewStore(settings);

        await store.load();

        expect(store.all, isEmpty);
        expect(settings.values[PublishedReviewStore.brokenKey], '{"geo:1,2":');
      },
    );

    test('eine falsch typisierte Zeile kostet nur ihr Feld', () async {
      final settings = _MemorySettings();
      settings.values[PublishedReviewStore.storageKey] = jsonEncode({
        'geo:1,2': _reviewJson('geo:1,2', opinion: 7),
        'geo:3,4': _reviewJson('geo:3,4'),
      });
      final store = PublishedReviewStore(settings);

      await store.load();

      expect(store.forSubject('geo:1,2')?.opinion, isNull);
      expect(store.forSubject('geo:3,4')?.rating, 4);
    });

    test('übernimmt Bilder beim Abgleich und schreibt sie fort', () async {
      final settings = _MemorySettings();
      final store = PublishedReviewStore(settings);

      await store.syncFrom(
        reviews: [
          Review(
            id: 'sig',
            subject: 'geo:1,2',
            rating: 4,
            createdAt: DateTime.utc(2026, 1, 1),
            images: const [
              ReviewImage(src: 'https://files.mangrove.reviews/a'),
            ],
          ),
        ],
        deletions: const {},
      );

      expect(store.forSubject('geo:1,2')?.images, const [
        ReviewImage(src: 'https://files.mangrove.reviews/a'),
      ]);

      final reloaded = PublishedReviewStore(settings);
      await reloaded.load();
      expect(reloaded.forSubject('geo:1,2')?.images, const [
        ReviewImage(src: 'https://files.mangrove.reviews/a'),
      ]);
    });
  });

  group('ReviewIdentityStore', () {
    test(
      'legt keinen neuen Schlüssel an, wenn die Ablage unlesbar ist',
      () async {
        final settings = _MemorySettings();
        settings.values[ReviewIdentityStore.storageKey] = 'nicht json';

        final store = ReviewIdentityStore(
          settings,
          iterations: IdentityVault.minIterations,
        );
        await store.load();

        expect(store.hasUnreadableVault, isTrue);
        expect(store.hasIdentity, isFalse);
        await expectLater(
          store.create('ein sehr langes Passwort'),
          throwsA(isA<VaultException>()),
        );
        expect(settings.values[ReviewIdentityStore.storageKey], 'nicht json');
      },
    );

    test('ein Umschlag fremder Form gilt als unlesbar', () async {
      final settings = _MemorySettings();
      settings.values[ReviewIdentityStore.storageKey] = jsonEncode({'v': 2});

      final store = ReviewIdentityStore(
        settings,
        iterations: IdentityVault.minIterations,
      );
      await store.load();

      expect(store.hasUnreadableVault, isTrue);
    });

    test('eine Sicherung räumt den Fehler wieder weg', () async {
      final settings = _MemorySettings();
      settings.values[ReviewIdentityStore.storageKey] = 'nicht json';

      final store = ReviewIdentityStore(
        settings,
        iterations: IdentityVault.minIterations,
      );
      await store.load();

      final vault = IdentityVault.seal(
        identity: ReviewIdentity.generate(),
        passphrase: 'ein sehr langes Passwort',
        iterations: IdentityVault.minIterations,
      );
      await store.importBackup(
        jsonEncode(vault),
        'ein sehr langes Passwort',
        replaceExisting: true,
      );

      expect(store.hasUnreadableVault, isFalse);
      expect(store.hasIdentity, isTrue);
      expect(store.isUnlocked, isTrue);
    });

    test('übernimmt einen umhüllten Schlüssel ohne Passphrase', () async {
      final settings = _MemorySettings();
      final store = ReviewIdentityStore(
        settings,
        iterations: IdentityVault.minIterations,
      );
      final vault = IdentityVault.seal(
        identity: ReviewIdentity.generate(),
        passphrase: 'ein sehr langes Passwort',
        iterations: IdentityVault.minIterations,
      );

      await store.installVault(
        Map<String, dynamic>.from(vault),
        replaceExisting: false,
      );

      expect(store.hasIdentity, isTrue);
      expect(store.isUnlocked, isFalse);
      expect(
        store.fingerprint,
        ReviewIdentity.fingerprintOfPem(vault['kid'] as String),
      );
    });

    test('verweigert das Ersetzen eines Schlüssels ohne Zustimmung', () async {
      final settings = _MemorySettings();
      final store = ReviewIdentityStore(
        settings,
        iterations: IdentityVault.minIterations,
      );
      final first = IdentityVault.seal(
        identity: ReviewIdentity.generate(),
        passphrase: 'ein sehr langes Passwort',
        iterations: IdentityVault.minIterations,
      );
      final second = IdentityVault.seal(
        identity: ReviewIdentity.generate(),
        passphrase: 'ein sehr langes Passwort',
        iterations: IdentityVault.minIterations,
      );
      await store.installVault(first, replaceExisting: true);

      await expectLater(
        store.installVault(second, replaceExisting: false),
        throwsA(isA<VaultException>()),
      );
      expect(
        store.fingerprint,
        ReviewIdentity.fingerprintOfPem(first['kid'] as String),
      );
    });
  });
}
