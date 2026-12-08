import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_maps/l10n/generated/app_localizations.dart';
import 'package:open_maps/src/places/publish_review.dart';
import 'package:open_maps/src/reviews/mangrove_publisher.dart';
import 'package:open_maps/src/reviews/mangrove_reviews.dart';
import 'package:open_maps/src/reviews/published_review_store.dart';
import 'package:open_maps/src/reviews/review_identity_store.dart';
import 'package:open_maps/src/settings/settings_sheet.dart';
import 'package:open_maps/src/storage/backup_files.dart';
import 'package:open_maps/src/storage/settings_store.dart';
import 'package:open_maps/src/storage/user_data_crypto.dart';
import 'package:open_maps/src/widgets/stars.dart';
import 'package:open_maps_core/open_maps_core.dart';

/// Ablage im Arbeitsspeicher, damit die Tests ohne Browser laufen.
class _MemorySettings implements SettingsStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

/// Dateidialog im Arbeitsspeicher: merkt sich, was gesichert wurde, gibt
/// zurück, was der Test zum Einlesen vorlegt, und kann einen Download
/// verweigern oder die Auswahl offen halten.
/// Eine Bewertung, wie sie der Abgleich liefert.
Review _review(
  String subject,
  String signature,
  double stars,
  String? opinion, {
  DateTime? at,
}) =>
    Review(
      id: signature,
      subject: subject,
      rating: stars,
      opinion: opinion,
      createdAt: at ?? DateTime.utc(2026, 1, 1),
    );

/// Eigene Bewertungen im Arbeitsspeicher.
class _FakeOwnReviews implements OwnReviewSource {
  List<Review> reviews = const [];
  Map<String, DateTime> deletions = const {};
  Object? error;

  @override
  Future<List<Review>> byKey(String kid) async {
    final error = this.error;
    if (error != null) throw error;
    return reviews;
  }

  @override
  Future<Map<String, DateTime>> deletionsByKey(String kid) async => deletions;
}

class _FakeBackupFiles implements BackupFiles {
  String? savedName;
  String? savedText;
  String? toPick;
  bool saveResult = true;

  /// Wenn gesetzt, endet `pick()` erst, wenn der Test den Completer füllt.
  Completer<String?>? pending;

  @override
  bool get supported => true;

  @override
  bool save(String name, String text) {
    savedName = name;
    savedText = text;
    return saveResult;
  }

  @override
  Future<String?> pick({Future<void>? abort}) async {
    final pending = this.pending;
    if (pending != null) return pending.future;
    return toPick;
  }
}

/// Ein winziges PNG für die Bildvorschau; die Bytes werden nicht geprüft.
const _imagePng =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJ'
    'AAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

Map<String, dynamic> _payloadOf(String jwt) {
  final part = jwt.split('.')[1];
  final padded = part + '=' * ((4 - part.length % 4) % 4);
  return jsonDecode(utf8.decode(base64Url.decode(padded))) as Map<String, dynamic>;
}

/// Ein Schlüssel, der schon angelegt und gesichert ist.
Future<ReviewIdentityStore> _readyIdentity() async {
  final store = ReviewIdentityStore(_MemorySettings());
  await store.create('ein-langes-geheimnis');
  await store.markAllBackedUp();
  return store;
}

void main() {
  group('MangrovePublisher', () {
    test('schickt das JWT als Text an /submit und rechnet Sterne um', () async {
      final identity = ReviewIdentity.generate();
      http.Request? sent;
      final publisher = MangrovePublisher(
        identity: identity,
        clientId: 'https://karte.example',
        client: MockClient((request) async {
          sent = request;
          return http.Response('Review is in the database.', 200);
        }),
      );

      await publisher.publish(ReviewDraft(
        subject: 'geo:52.37,9.73?q=Caf%C3%A9&u=25',
        rating: 4,
        opinion: 'Guter Kaffee',
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          1700000000 * 1000,
          isUtc: true,
        ),
      ));

      expect(sent, isNotNull);
      expect(sent!.method, 'POST');
      expect(sent!.url.toString(), 'https://api.mangrove.reviews/submit');
      // Reiner Text im Body – nur so bleibt die Anfrage ohne Preflight.
      expect(sent!.headers['content-type'], startsWith('text/plain'));

      final payload = _payloadOf(sent!.body);
      expect(payload['rating'], 75, reason: '4 Sterne sind 75 Punkte');
      expect(payload['sub'], 'geo:52.37,9.73?q=Caf%C3%A9&u=25');
      expect(payload['opinion'], 'Guter Kaffee');
      expect(payload['iat'], 1700000000);
      expect(payload['metadata'], {
        'license': 'CC-BY-SA-4.0',
        'client_id': 'https://karte.example',
      });
      expect(sent!.body.split('.'), hasLength(3));
    });

    test('schickt mit Nickname auch die Herkunft der App mit', () async {
      http.Request? sent;
      final publisher = MangrovePublisher(
        identity: ReviewIdentity.generate(),
        nickname: 'Ada',
        clientId: 'https://karte.example',
        client: MockClient((request) async {
          sent = request;
          return http.Response('Review is in the database.', 200);
        }),
      );

      await publisher.publish(ReviewDraft(
        subject: 'geo:52.37,9.73',
        rating: 4,
        createdAt: DateTime.now().toUtc(),
      ));

      expect(_payloadOf(sent!.body)['metadata'], {
        'license': 'CC-BY-SA-4.0',
        'nickname': 'Ada',
        'client_id': 'https://karte.example',
      });
    });

    test('meldet eine Ablehnung mit dem Grund des Servers', () async {
      final publisher = MangrovePublisher(
        identity: ReviewIdentity.generate(),
        client: MockClient(
          (request) async => http.Response('Rating must be in range', 400),
        ),
      );

      expect(
        () => publisher.publish(ReviewDraft(
          subject: 'https://example.com',
          rating: 3,
          createdAt: DateTime.now().toUtc(),
        )),
        throwsA(
          isA<MangroveException>().having(
            (e) => e.message,
            'message',
            allOf(contains('400'), contains('Rating must be in range')),
          ),
        ),
      );
    });
  });

  group('ReviewIdentityStore', () {
    test('legt einen Schlüssel an, sperrt und entsperrt ihn wieder', () async {
      final settings = _MemorySettings();
      final store = ReviewIdentityStore(settings);

      await store.create('ein-langes-geheimnis');
      expect(store.hasIdentity, isTrue);
      expect(store.isUnlocked, isTrue);
      expect(store.fingerprint, matches(r'^[0-9A-F]{4} [0-9A-F]{4} [0-9A-F]{4} [0-9A-F]{4}$'));

      store.lock();
      expect(store.isUnlocked, isFalse);
      await store.unlock('ein-langes-geheimnis');
      expect(store.fingerprint, isNotNull);
    });

    test('verweigert die falsche Passphrase', () async {
      final store = ReviewIdentityStore(_MemorySettings());
      await store.create('ein-langes-geheimnis');
      store.lock();

      expect(() => store.unlock('falsch'), throwsA(isA<VaultException>()));
      expect(store.isUnlocked, isFalse);
    });

    test('verlangt eine Sicherung, bis eine geschrieben wurde', () async {
      final store = ReviewIdentityStore(_MemorySettings());
      expect(store.needsBackup, isFalse,
          reason: 'ohne Schlüssel nichts zu sichern');

      await store.create('ein-langes-geheimnis');
      expect(store.needsBackup, isTrue);

      await store.writeBackup(_FakeBackupFiles());
      expect(store.needsBackup, isFalse);
    });

    test('gilt nach dem Einlesen einer Sicherung als gesichert', () async {
      final source = ReviewIdentityStore(_MemorySettings());
      await source.create('ein-langes-geheimnis');

      final target = ReviewIdentityStore(_MemorySettings());
      await target.importBackup(
        source.exportBackup()!,
        'ein-langes-geheimnis',
      );
      expect(target.needsBackup, isFalse);
    });

    test('merkt sich den Nickname je ID', () async {
      final settings = _MemorySettings();
      final store = ReviewIdentityStore(settings);
      await store.create('ein-langes-geheimnis');
      final kid = store.fingerprint!;
      expect(store.nicknameFor(kid), isNull);

      await store.setNicknameFor(kid, '  Ada  ');
      expect(store.nicknameFor(kid), 'Ada');

      final again = ReviewIdentityStore(settings);
      await again.load();
      expect(again.nicknameFor(kid), 'Ada',
          reason: 'gilt nach dem Neustart weiter');

      await again.setNicknameFor(kid, '   ');
      expect(again.nicknameFor(kid), isNull, reason: 'leer heißt kein Name');
    });

    test('setzt die Sicherungsmarke nur, wenn der Browser den Download annimmt',
        () async {
      final store = ReviewIdentityStore(_MemorySettings(),
          );
      await store.create('ein-langes-geheimnis');
      expect(store.needsBackup, isTrue);

      final refusing = _FakeBackupFiles()..saveResult = false;
      await expectLater(
        () => store.writeBackup(refusing),
        throwsA(isA<VaultException>()),
      );
      expect(store.needsBackup, isTrue, reason: 'ohne Download keine Marke');
    });

    test('ergänzt eine fremde Sicherung, statt den Schlüssel zu ersetzen',
        () async {
      final settings = _MemorySettings();
      final store = ReviewIdentityStore(settings,
          );
      await store.create('ein-langes-geheimnis');
      final vorher = store.fingerprint;

      final other = ReviewIdentityStore(_MemorySettings(),
          );
      await other.create('ein-langes-geheimnis');
      final fremd = other.exportBackup()!;

      await store.importBackup(fremd, 'ein-langes-geheimnis');

      expect(store.identities, hasLength(2));
      expect(store.fingerprints, contains(vorher));
      expect(store.fingerprints, contains(other.fingerprint));
      expect(store.fingerprint, other.fingerprint,
          reason: 'die jüngere ID wird zur Haupt-ID');
      expect(store.needsBackup, isFalse);

      final abgelegt = jsonDecode(
        settings.values[ReviewIdentityStore.storageKey]!,
      ) as Map;
      final rows = abgelegt['identities'] as List;
      expect(rows, hasLength(2));
      final imported = (rows.last as Map)['vault'] as Map;
      expect(imported['kid'], jsonDecode(fremd)['kid']);
      expect(imported['v'], 2);
      expect(imported['createdAt'], jsonDecode(fremd)['createdAt']);
    });

    test('ändert die Master-Passphrase für alle Master-IDs', () async {
      final store = ReviewIdentityStore(
        _MemorySettings(),
        
      );
      await store.create('ein-langes-geheimnis');
      await store.createAdditional();
      await store.markAllBackedUp();
      final ids = store.identities.map((i) => i.fingerprint).toList();

      await store.changeMasterPassphrase(
        'ein-langes-geheimnis',
        'ein-noch-laengeres-geheimnis',
      );
      store.lock();
      await expectLater(
        store.unlock('ein-langes-geheimnis'),
        throwsA(isA<VaultException>()),
      );
      await store.unlock('ein-noch-laengeres-geheimnis');
      for (final fingerprint in ids) {
        await store.ensureUnlocked(fingerprint);
        expect(store.isUnlockedFor(fingerprint), isTrue);
      }
      expect(store.identities.every((i) => i.backupStale), isTrue);
    });

    test('entsperrt und versiegelt auch über ein Isolate', () async {
      final store = ReviewIdentityStore(
        _MemorySettings(),
        
        argonMemoryKiB: IdentityVault.minArgonMemoryKiB,
        argonIterations: 1,
        useIsolate: true,
      );
      await store.create('ein-langes-geheimnis');
      store.lock();

      await expectLater(
        store.unlock('falsch-aber-lang-genug'),
        throwsA(
          isA<VaultException>().having(
            (e) => e.wrongPassphrase,
            'wrongPassphrase',
            isTrue,
          ),
        ),
      );
      await store.unlock('ein-langes-geheimnis');
      expect(store.isUnlocked, isTrue);
    });

    test('bewahrt die Passphrase-Art im Export und Import', () async {
      final source = ReviewIdentityStore(
        _MemorySettings(),
        
      );
      await source.create('ein-langes-geheimnis');
      final ownFingerprint = await source.createAdditional(
        ownPassphrase: true,
        passphrase: 'eine-eigene-passphrase',
      );
      final exported = source.exportVaults();
      expect(
        exported.any((vault) => vault['passphraseKind'] == 'own'),
        isTrue,
      );

      final target = ReviewIdentityStore(
        _MemorySettings(),
        
      );
      await target.installVaults(exported);
      final own = target.identities
          .firstWhere((info) => info.fingerprint == ownFingerprint);
      expect(own.passphrase, IdentityPassphrase.own);
    });

    test('fragt bei einer falsch gemerkten Passphrase erneut', () async {
      final store = ReviewIdentityStore(
        _MemorySettings(),
        
      );
      await store.create('ein-langes-geheimnis');
      final first = store.fingerprint!;
      final secondVault = IdentityVault.sealV2(
        identity: ReviewIdentity.generate(),
        passphrase: 'eine-andere-passphrase',
        memoryKiB: IdentityVault.minArgonMemoryKiB,
        iterations: 1,
      );
      secondVault[ReviewIdentityStore.passphraseKindKey] = 'master';
      await store.installVaults([secondVault]);
      final second = ReviewIdentity.fingerprintOfPem(
        secondVault['kid']! as String,
      );
      store.lock();

      // Die zweite ID setzt die falsche Master-Passphrase in den Cache.
      await store.unlockOne(second, 'eine-andere-passphrase');
      await expectLater(
        store.ensureUnlocked(first),
        throwsA(isA<PassphraseRequired>()),
        reason: 'statt einer endgültigen VaultException muss der Dialog kommen',
      );
    });

    test('unlesbare Einträge blockieren das Überschreiben', () async {
      final settings = _MemorySettings();
      settings.values[ReviewIdentityStore.storageKey] = jsonEncode({
        'active': null,
        'activePinned': false,
        'identities': [
          {
            'vault': {'v': 2, 'kid': 'x'},
            'passphrase': 'master',
          },
        ],
      });
      final store = ReviewIdentityStore(
        settings,
        
      );
      await store.load();

      expect(store.hasUnreadableVault, isTrue);
      expect(store.hasIdentity, isFalse);
      expect(settings.values[ReviewIdentityStore.brokenKey], isNotNull);
      await expectLater(
        store.create('ein-langes-geheimnis'),
        throwsA(isA<VaultException>()),
      );
      expect(
        settings.values[ReviewIdentityStore.storageKey],
        contains('"v":2'),
        reason: 'die Rohdaten bleiben stehen',
      );
    });

    test('legt keinen zweiten Schlüssel an', () async {
      final store = ReviewIdentityStore(_MemorySettings());
      await store.create('ein-langes-geheimnis');
      final fingerprint = store.fingerprint;

      expect(() => store.create('anderes'), throwsA(isA<VaultException>()));
      expect(store.fingerprint, fingerprint,
          reason: 'der bestehende Schlüssel bleibt');
    });

    test('findet den Schlüssel nach einem Neustart wieder', () async {
      final settings = _MemorySettings();
      final first = ReviewIdentityStore(settings);
      await first.create('ein-langes-geheimnis');

      final second = ReviewIdentityStore(settings);
      await second.load();
      expect(second.hasIdentity, isTrue);
      expect(second.isUnlocked, isFalse);
      expect(second.fingerprint, first.fingerprint);
    });

    test('weist fremden Text als Sicherung zurück', () async {
      final store = ReviewIdentityStore(_MemorySettings());
      expect(
        () => store.importBackup(
          '{"v":1}',
          'ein-langes-geheimnis',
        ),
        throwsA(isA<VaultException>()),
      );
    });
  });

  group('PublishReviewSection', () {
    Future<void> pump(
      WidgetTester tester, {
      required ReviewIdentityStore identity,
      required http.Client client,
      BackupFiles files = const BrowserBackupFiles(),
      PublishedReviewStore? published,
      int? stars,
      String note = 'Guter Kaffee',
      List<ReviewImage> images = const [],
      bool? preventProfiling,
      int? reviewsPerIdentity,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: PublishReviewSection(
                place: Place.create(lat: 52.37, lon: 9.73, name: 'Café')
                    .copyWith(myRating: stars, note: note, images: images),
                identity: identity,
                published:
                    published ?? PublishedReviewStore(_MemorySettings()),
                preventProfiling: preventProfiling,
                reviewsPerIdentity: reviewsPerIdentity,
                client: client,
                files: files,
              ),
            ),
          ),
        ),
      );
    }

    Future<void> tapPublish(WidgetTester tester) async {
      await tester.tap(
        find.widgetWithText(FilledButton, 'Veröffentlichen'),
      );
      await tester.pumpAndSettle();
    }

    Future<void> consent(WidgetTester tester) async {
      await tapPublish(tester);
      await tester.tap(
        find.widgetWithText(FilledButton, 'Einverstanden, veröffentlichen'),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('weist ohne Schlüssel den Weg in die Einstellungen',
        (tester) async {
      final identity = ReviewIdentityStore(_MemorySettings());
      var calls = 0;
      await pump(
        tester,
        identity: identity,
        stars: 4,
        client: MockClient((request) async {
          calls++;
          return http.Response('', 200);
        }),
      );

      expect(
        find.textContaining('Mangrove nimmt nur signierte'),
        findsOneWidget,
        reason: 'der Hinweis nennt den Grund',
      );

      // Ohne Schlüssel wird kein Formular gezeigt, nur Hinweis und Weg zum
      // Schlüssel.
      expect(find.byType(StarsInput), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Veröffentlichen'), findsNothing);
      expect(calls, 0);

      await tester.tap(find.widgetWithText(
        OutlinedButton,
        'Schlüssel anlegen oder importieren',
      ));
      await tester.pumpAndSettle();
      // Direkt bei den Mangrove-Bewertungen, nicht in der Übersicht.
      expect(find.text('Mangrove-Bewertungen'), findsOneWidget);
      expect(find.text('Kein Signaturschlüssel hinterlegt.'), findsOneWidget);
      expect(identity.hasIdentity, isFalse);
    });

    testWidgets('veröffentlicht mit vorhandenem Schlüssel', (tester) async {
      final identity = await _readyIdentity();
      String? submitted;
      final client = MockClient((request) async {
        submitted = request.body;
        return http.Response('Review is in the database.', 200);
      });
      await pump(tester, identity: identity, client: client, stars: 4);

      await consent(tester);

      expect(submitted, isNotNull);
      final payload = _payloadOf(submitted!);
      expect(payload['rating'], 75);
      // Ohne Browser-Herkunft (im Test `file://`) bleibt nur die Lizenz.
      expect(payload['metadata'], {'license': 'CC-BY-SA-4.0'});
      expect(find.text('Bei Mangrove veröffentlicht.'), findsOneWidget);
    });

    testWidgets('ohne POI wird der Name abgefragt und geht ins Subjekt',
        (tester) async {
      final identity = await _readyIdentity();
      String? submitted;
      final client = MockClient((request) async {
        submitted = request.body;
        return http.Response('Review is in the database.', 200);
      });
      await pump(tester, identity: identity, client: client, stars: 4);

      // Ohne OSM-Herkunft trägt der Name das Subjekt; er steht im Block.
      expect(find.text('Name des Ortes'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Name des Ortes'),
        'Café Kranz',
      );
      await tester.pumpAndSettle();

      await consent(tester);

      expect(
        _payloadOf(submitted!)['sub'],
        'geo:52.37,9.73?q=Caf%C3%A9%20Kranz&u=25',
      );
    });

    testWidgets('mit OSM-Herkunft gibt es kein Namensfeld', (tester) async {
      final identity = await _readyIdentity();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: PublishReviewSection(
              place: Place.create(
                lat: 52.37,
                lon: 9.73,
                name: 'Café',
                source: PlaceSource.osm,
                sourceRef: 'osm:node/1',
              ),
              identity: identity,
              published: PublishedReviewStore(_MemorySettings()),
              client: MockClient((request) async => http.Response('', 200)),
            ),
          ),
        ),
      );

      expect(find.text('Name des Ortes'), findsNothing);
    });

    testWidgets('eine Adresse fragt den Namen trotz OSM-Gebäude ab',
        (tester) async {
      final identity = await _readyIdentity();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: PublishReviewSection(
              place: Place.create(
                lat: 52.373824,
                lon: 9.7315587,
                name: 'Am Marstall 19, 30159 Hannover',
                source: PlaceSource.osm,
                sourceRef: 'osm:way/1063157435',
              ),
              identity: identity,
              published: PublishedReviewStore(_MemorySettings()),
              client: MockClient((request) async => http.Response('', 200)),
              askPlaceName: true,
            ),
          ),
        ),
      );

      expect(find.text('Name des Ortes'), findsOneWidget);
    });

    testWidgets('übernimmt private Bilder und lädt sie vor dem Signieren hoch',
        (tester) async {
      final identity = await _readyIdentity();
      http.Request? upload;
      String? submitted;
      final client = MockClient((request) async {
        if (request.method == 'PUT') {
          upload = request;
          return http.Response('["hash_1"]', 200);
        }
        submitted = request.body;
        return http.Response('', 200);
      });
      await pump(
        tester,
        identity: identity,
        client: client,
        stars: 4,
        images: const [ReviewImage(src: _imagePng, label: 'Terrasse')],
      );

      await tester.tap(find.byTooltip('Bilder hinzufügen'));
      await tester.pump();
      await tester.tap(find.text('Aus privater Bewertung übernehmen (1)'));
      await tester.pump();
      await consent(tester);

      expect(upload, isNotNull);
      expect(upload!.url.path, '/');
      expect(_payloadOf(submitted!)['images'], [
        {'src': 'https://files.mangrove.reviews/hash_1', 'label': 'Terrasse'},
      ]);
    });

    testWidgets('nennt den Nickname im Zustimmungsdialog und schickt ihn mit',
        (tester) async {
      final identity = await _readyIdentity();
      await identity.setNicknameFor(identity.fingerprint, 'Ada');
      String? submitted;
      await pump(
        tester,
        identity: identity,
        stars: 4,
        client: MockClient((request) async {
          submitted = request.body;
          return http.Response('', 200);
        }),
      );

      await tapPublish(tester);
      expect(find.text('Als Name erscheint: Ada'), findsOneWidget);

      await tester.tap(
        find.widgetWithText(FilledButton, 'Einverstanden, veröffentlichen'),
      );
      await tester.pumpAndSettle();

      expect(_payloadOf(submitted!)['metadata'], {
        'license': 'CC-BY-SA-4.0',
        'nickname': 'Ada',
      });
    });

    testWidgets('sagt im Zustimmungsdialog, wenn kein Name gesetzt ist',
        (tester) async {
      final identity = await _readyIdentity();
      await pump(
        tester,
        identity: identity,
        stars: 4,
        client: MockClient((request) async => http.Response('', 200)),
      );

      await tapPublish(tester);
      expect(
        find.text('Ohne Nickname erscheint die Bewertung als anonym.'),
        findsOneWidget,
      );
    });

    testWidgets('nennt die Lizenz und veröffentlicht ohne Zustimmung nichts',
        (tester) async {
      final identity = await _readyIdentity();
      var calls = 0;
      await pump(
        tester,
        identity: identity,
        stars: 4,
        client: MockClient((request) async {
          calls++;
          return http.Response('', 200);
        }),
      );

      await tapPublish(tester);
      expect(find.text('Bei Mangrove veröffentlichen?'), findsOneWidget);
      expect(
        find.textContaining('CC BY-SA 4.0'),
        findsOneWidget,
        reason: 'der Dialog nennt die Lizenz',
      );

      await tester.tap(find.widgetWithText(TextButton, 'Abbrechen'));
      await tester.pumpAndSettle();
      expect(calls, 0);
    });

    testWidgets('ändert die veröffentlichte Bewertung', (tester) async {
      final identity = await _readyIdentity();
      final published = PublishedReviewStore(_MemorySettings());
      final sent = <String>[];
      await pump(
        tester,
        identity: identity,
        published: published,
        stars: 4,
        client: MockClient((request) async {
          sent.add(request.body);
          return http.Response('Review is in the database.', 200);
        }),
      );

      await consent(tester);
      expect(sent, hasLength(1));
      final subject = 'geo:52.37,9.73?q=Caf%C3%A9&u=25';
      final signature = sent.first.split('.').last;
      expect(_payloadOf(sent.first)['sub'], subject);

      // Erst „Bearbeiten": ohne das sind Sterne und Text nur zu lesen.
      expect(
        find.widgetWithText(FilledButton, 'Änderungen veröffentlichen'),
        findsNothing,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Bearbeiten'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Doch besser');
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, 'Änderungen veröffentlichen'),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, 'Einverstanden, veröffentlichen'),
      );
      await tester.pumpAndSettle();

      expect(sent, hasLength(2));
      final payload = _payloadOf(sent.last);
      expect(payload['sub'], 'urn:maresi:$signature');
      expect(payload['action'], 'edit');
      expect(payload['opinion'], 'Doch besser');
      expect(find.text('Änderung veröffentlicht.'), findsOneWidget);

      final record = published.forSubject(subject);
      expect(record, isNotNull);
      expect(record!.opinion, 'Doch besser');
      expect(record.signature, signature, reason: 'Kennung bleibt die erste');
      expect(record.editedAt, isNotNull);
    });

    testWidgets('gibt die Felder erst nach „Bearbeiten" frei', (tester) async {
      final identity = await _readyIdentity();
      final published = PublishedReviewStore(_MemorySettings());
      await pump(
        tester,
        identity: identity,
        published: published,
        stars: 4,
        client: MockClient(
          (_) async => http.Response('Review is in the database.', 200),
        ),
      );

      await consent(tester);

      // Veröffentlicht: Sterne und Text sind Vorschau, kein Veröffentlichen.
      expect(
        tester.widget<StarsInput>(find.byType(StarsInput)).enabled,
        isFalse,
        reason: 'Sterne nur zu lesen',
      );
      expect(
        tester.widget<StarsInput>(find.byType(StarsInput)).value,
        4,
        reason: 'die abgegebene Bewertung bleibt sichtbar',
      );
      expect(
        find.byType(TextField),
        findsNothing,
        reason: 'kein Eingabefeld, sondern eine Vorschau',
      );
      expect(find.text('Vorschau'), findsOneWidget);
      expect(
        find.widgetWithText(FilledButton, 'Änderungen veröffentlichen'),
        findsNothing,
      );
      expect(find.widgetWithText(FilledButton, 'Bearbeiten'), findsOneWidget);

      // „Bearbeiten" öffnet die Felder.
      await tester.tap(find.widgetWithText(FilledButton, 'Bearbeiten'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      expect(
        tester.widget<StarsInput>(find.byType(StarsInput)).enabled,
        isTrue,
      );
      expect(find.widgetWithText(TextButton, 'Abbrechen'), findsOneWidget);
      expect(find.text('Vorschau'), findsNothing);

      // „Abbrechen" stellt den veröffentlichten Stand her und schließt wieder.
      await tester.enterText(find.byType(TextField), 'Verworfen');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Abbrechen'));
      await tester.pumpAndSettle();
      expect(
        find.text('Guter Kaffee'),
        findsOneWidget,
        reason: 'zurück auf den veröffentlichten Text',
      );
      expect(find.byType(TextField), findsNothing);
      expect(
        find.widgetWithText(FilledButton, 'Bearbeiten'),
        findsOneWidget,
      );
    });

    testWidgets('löscht die veröffentlichte Bewertung', (tester) async {
      final identity = await _readyIdentity();
      final published = PublishedReviewStore(_MemorySettings());
      final sent = <String>[];
      await pump(
        tester,
        identity: identity,
        published: published,
        stars: 4,
        client: MockClient((request) async {
          sent.add(request.body);
          return http.Response('Review is in the database.', 200);
        }),
      );

      await consent(tester);
      final subject = 'geo:52.37,9.73?q=Caf%C3%A9&u=25';
      final signature = sent.first.split('.').last;

      await tester.tap(find.widgetWithText(OutlinedButton, 'Löschen'));
      await tester.pumpAndSettle();
      expect(find.text('Bewertung bei Mangrove löschen?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Löschen'));
      await tester.pumpAndSettle();

      expect(sent, hasLength(2));
      final payload = _payloadOf(sent.last);
      expect(payload['sub'], 'urn:maresi:$signature');
      expect(payload['action'], 'delete');
      expect(find.text('Bei Mangrove gelöscht.'), findsOneWidget);
      expect(published.forSubject(subject)!.isDeleted, isTrue);

      // Sterne und Text sind geleert: eine neue Bewertung beginnt bei null.
      expect(
        tester.widget<StarsInput>(find.byType(StarsInput)).value,
        isNull,
        reason: 'keine Sterne mehr gesetzt',
      );
      expect(
        tester
            .widget<TextField>(find.byType(TextField).last)
            .controller
            ?.text,
        isEmpty,
        reason: 'Textfeld geleert',
      );

      // Keine Felder entfernen: nach einem Löschen ist eine neue Bewertung
      // möglich, und dafür braucht es Sterne, Namen und Text.
      expect(find.byType(TextField), findsNWidgets(2));
      expect(
        find.widgetWithText(FilledButton, 'Veröffentlichen'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(
              FilledButton,
              'Veröffentlichen',
            ))
            .onPressed,
        isNotNull,
        reason: 'eine neue Bewertung muss möglich sein',
      );
    });

    testWidgets('holt beim Löschen die Passphrase, wenn der Schlüssel gesperrt ist',
        (tester) async {
      final identity = await _readyIdentity();
      final published = PublishedReviewStore(_MemorySettings());
      final sent = <String>[];
      final client = MockClient((request) async {
        sent.add(request.body);
        return http.Response('Review is in the database.', 200);
      });
      await pump(
        tester,
        identity: identity,
        published: published,
        stars: 4,
        client: client,
      );

      // Veröffentlichen (dabei entsperrt), dann sperren.
      await consent(tester);
      expect(sent, hasLength(1));
      identity.lock();

      await tester.tap(find.widgetWithText(OutlinedButton, 'Löschen'));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Löschen'),
      ));
      await tester.pumpAndSettle();

      // Erst die Passphrase: ohne sie darf nichts geschehen.
      expect(find.text('Schlüssel entsperren'), findsOneWidget);
      expect(sent, hasLength(1));

      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'ein-langes-geheimnis',
      );
      await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(FilledButton),
      ));
      await tester.pumpAndSettle();

      expect(sent, hasLength(2));
      expect(_payloadOf(sent.last)['action'], 'delete');
      expect(find.text('Bei Mangrove gelöscht.'), findsOneWidget);
    });

    testWidgets('sagt es, wenn die Passphrase nicht stimmt', (tester) async {
      final identity = await _readyIdentity();
      final published = PublishedReviewStore(_MemorySettings());
      final sent = <String>[];
      await pump(
        tester,
        identity: identity,
        published: published,
        stars: 4,
        client: MockClient((request) async {
          sent.add(request.body);
          return http.Response('Review is in the database.', 200);
        }),
      );

      await consent(tester);
      identity.lock();

      await tester.tap(find.widgetWithText(OutlinedButton, 'Löschen'));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Löschen'),
      ));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'falsche-passphrase-123',
      );
      await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(FilledButton),
      ));
      await tester.pumpAndSettle();

      expect(sent, hasLength(1), reason: 'nichts gelöscht');
      expect(find.textContaining('Passphrase'), findsOneWidget);
      expect(
        published.forSubject('geo:52.37,9.73?q=Caf%C3%A9&u=25')!.isDeleted,
        isFalse,
      );
    });

    testWidgets('fragt auch beim Ändern nach der Passphrase', (tester) async {
      final identity = await _readyIdentity();
      final published = PublishedReviewStore(_MemorySettings());
      final sent = <String>[];
      await pump(
        tester,
        identity: identity,
        published: published,
        stars: 4,
        client: MockClient((request) async {
          sent.add(request.body);
          return http.Response('Review is in the database.', 200);
        }),
      );

      await consent(tester);
      identity.lock();

      await tester.tap(find.widgetWithText(FilledButton, 'Bearbeiten'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Doch besser');
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, 'Änderungen veröffentlichen'),
      );
      await tester.pumpAndSettle();

      // Erst entsperren, dann einwilligen: die ID steht vor der Einwilligung
      // fest.
      expect(find.text('Schlüssel entsperren'), findsOneWidget);
      expect(sent, hasLength(1));
      await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(TextButton, 'Abbrechen'),
      ));
      await tester.pumpAndSettle();
    });

    testWidgets('die private Notiz überschreibt den öffentlichen Text nicht',
        (tester) async {
      final identity = await _readyIdentity();
      final published = PublishedReviewStore(_MemorySettings());
      await pump(
        tester,
        identity: identity,
        published: published,
        stars: 4,
        note: 'privat zuerst',
        client: MockClient(
          (request) async => http.Response('Review is in the database.', 200),
        ),
      );

      await consent(tester);
      // Der öffentliche Text startet als Kopie der privaten Notiz …
      expect(find.text('privat zuerst'), findsOneWidget);

      // … und bleibt danach sein eigener, auch wenn die private Notiz wechselt.
      await pump(
        tester,
        identity: identity,
        published: published,
        stars: 4,
        note: 'privat geändert',
        client: MockClient(
          (request) async => http.Response('Review is in the database.', 200),
        ),
      );
      expect(find.text('privat zuerst'), findsOneWidget);
      expect(find.text('privat geändert'), findsNothing);
    });

    testWidgets('verlangt erst Sterne', (tester) async {
      final identity = await _readyIdentity();
      await pump(
        tester,
        identity: identity,
        client: MockClient((request) async => http.Response('', 200)),
      );

      await tapPublish(tester);
      expect(find.text('Erst Sterne vergeben.'), findsOneWidget);
    });

    testWidgets('fragt vor dem Signieren nach der Passphrase', (tester) async {
      final identity = _MemorySettings();
      final store = ReviewIdentityStore(identity);
      await store.create('ein-langes-geheimnis');
      await store.markAllBackedUp();
      store.lock();

      var calls = 0;
      await pump(
        tester,
        identity: store,
        stars: 4,
        client: MockClient((request) async {
          calls++;
          return http.Response('', 200);
        }),
      );

      await tapPublish(tester);
      await tester.pumpAndSettle();

      // Erst entsperren, dann einwilligen.
      expect(find.text('Schlüssel entsperren'), findsOneWidget);
      expect(calls, 0);

      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'ein-langes-geheimnis',
      );
      await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(FilledButton),
      ));
      await tester.pumpAndSettle();

      await tester.tap(
        find.widgetWithText(FilledButton, 'Einverstanden, veröffentlichen'),
      );
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(store.isUnlocked, isTrue);
    });

    testWidgets('fragt nach der eingestellten Zahl nach einer neuen ID',
        (tester) async {
      final identity = await _readyIdentity();
      final published = PublishedReviewStore(_MemorySettings());
      for (var i = 0; i < 2; i++) {
        await published.save(
          PublishedReview(
            subject: 'geo:48.0,11.0?q=Ort$i',
            signature: 'sig$i',
            rating: 4,
            publishedAt: DateTime.utc(2026, 1, 1),
            identity: identity.fingerprint,
          ),
        );
      }
      final files = _FakeBackupFiles();
      String? submitted;
      final client = MockClient((request) async {
        submitted = request.body;
        return http.Response('Review is in the database.', 200);
      });

      await pump(
        tester,
        identity: identity,
        published: published,
        client: client,
        files: files,
        stars: 4,
        preventProfiling: true,
        reviewsPerIdentity: 2,
      );

      await tapPublish(tester);
      expect(find.text('Neue ID anlegen?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Neue ID anlegen'));
      await tester.pumpAndSettle();

      // Einwilligung zuerst, dann die Sicherung der neuen ID.
      await tester.tap(
        find.widgetWithText(FilledButton, 'Einverstanden, veröffentlichen'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Signaturschlüssel sichern'), findsOneWidget);
      await tester.tap(
        find.widgetWithText(FilledButton, 'Sicherung herunterladen'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Weiter'));
      await tester.pumpAndSettle();

      expect(identity.identities, hasLength(2));
      expect(files.savedName, endsWith('.mangrove-id'));
      expect(submitted, isNotNull);
    });

    testWidgets('sichert im Sicherungsdialog auch alle IDs in einer Datei',
        (tester) async {
      final store = ReviewIdentityStore(_MemorySettings());
      await store.create('ein-langes-geheimnis');

      final files = _FakeBackupFiles();
      await pump(
        tester,
        identity: store,
        files: files,
        stars: 4,
        client: MockClient((request) async => http.Response('', 200)),
      );

      await consent(tester);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Alle IDs sichern'));
      await tester.pumpAndSettle();

      // Hier entsteht kein Schlüssel, sondern eine Sicherungsdatei – der Knopf
      // darf deshalb nicht „Schlüssel anlegen" heißen.
      expect(
        find.widgetWithText(FilledButton, 'Alle IDs sichern'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(FilledButton, 'Schlüssel anlegen'),
        findsNothing,
      );

      final fields = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      for (var i = 0; i < fields.evaluate().length; i++) {
        await tester.enterText(fields.at(i), 'ein-langes-geheimnis');
      }
      await tester.tap(find.widgetWithText(FilledButton, 'Alle IDs sichern'));
      await tester.pumpAndSettle();
      expect(files.savedName, startsWith('mangrove-ids-'));
    });

    testWidgets('zwingt zur Sicherung, wenn noch keine geschrieben wurde',
        (tester) async {
      final store = ReviewIdentityStore(_MemorySettings());
      await store.create('ein-langes-geheimnis');

      var calls = 0;
      final files = _FakeBackupFiles();
      await pump(
        tester,
        identity: store,
        files: files,
        stars: 4,
        client: MockClient((request) async {
          calls++;
          return http.Response('', 200);
        }),
      );

      await consent(tester);

      expect(find.text('Signaturschlüssel sichern'), findsOneWidget);
      expect(calls, 0, reason: 'ohne Sicherung geht nichts raus');

      await tester.tap(
        find.widgetWithText(FilledButton, 'Sicherung herunterladen'),
      );
      await tester.pumpAndSettle();
      expect(files.savedName, endsWith('.mangrove-id'));
      expect(find.text('Sicherung heruntergeladen.'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Weiter'));
      await tester.pumpAndSettle();

      expect(calls, 1);
      expect(store.needsBackup, isFalse);
    });

    testWidgets('veröffentlicht nicht, wenn die Sicherung abgebrochen wird',
        (tester) async {
      final store = ReviewIdentityStore(_MemorySettings());
      await store.create('ein-langes-geheimnis');

      var calls = 0;
      await pump(
        tester,
        identity: store,
        files: _FakeBackupFiles(),
        stars: 4,
        client: MockClient((request) async {
          calls++;
          return http.Response('', 200);
        }),
      );

      await consent(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Abbrechen'));
      await tester.pumpAndSettle();

      expect(calls, 0);
      expect(store.needsBackup, isTrue,
          reason: 'die Sicherung bleibt verlangt');
    });
  });

  group('PublishedReviewStore', () {
    const subject = 'geo:52.37,9.73?q=Caf%C3%A9&u=25';

    test('übernimmt fremde Bewertungen', () async {
      final store = PublishedReviewStore(_MemorySettings());
      await store.syncFrom(
        reviews: [_review(subject, 'sig1', 4, 'gut')],
        deletions: const {},
      );

      final record = store.forSubject(subject);
      expect(record, isNotNull);
      expect(record!.signature, 'sig1');
      expect(record.rating, 4);
      expect(record.opinion, 'gut');
      expect(record.publishedAt, DateTime.utc(2026, 1, 1));
      expect(record.editedAt, isNull);
    });

    test('behält die eigene Veröffentlichungszeit beim Abgleich', () async {
      final store = PublishedReviewStore(_MemorySettings());
      await store.syncFrom(
        reviews: [_review(subject, 'sig1', 4, 'gut')],
        deletions: const {},
      );
      final first = store.forSubject(subject)!;

      await store.syncFrom(
        reviews: [
          _review(subject, 'sig1', 5, 'sehr gut',
              at: DateTime.utc(2026, 6, 1)),
        ],
        deletions: const {},
      );

      final again = store.forSubject(subject)!;
      expect(again.rating, 5);
      expect(again.opinion, 'sehr gut');
      expect(again.publishedAt, first.publishedAt,
          reason: 'der Server kennt nur die jüngste Fassung');
      expect(again.editedAt, isNotNull);
    });

    test('markiert gelöschte Bewertungen', () async {
      final store = PublishedReviewStore(_MemorySettings());
      await store.syncFrom(
        reviews: [_review(subject, 'sig1', 4, 'gut')],
        deletions: const {},
      );

      await store.syncFrom(
        reviews: const [],
        deletions: {'sig1': DateTime.utc(2026, 1, 2)},
      );

      final record = store.forSubject(subject)!;
      expect(record.isDeleted, isTrue);
      expect(record.deletedAt, DateTime.utc(2026, 1, 2));
    });

    test('eine neue Bewertung am selben Ort ersetzt die alte', () async {
      final store = PublishedReviewStore(_MemorySettings());
      await store.syncFrom(
        reviews: [_review(subject, 'sig1', 4, 'gut')],
        deletions: const {},
      );

      await store.syncFrom(
        reviews: [_review(subject, 'sig2', 3, 'anders')],
        deletions: const {},
      );

      final record = store.forSubject(subject)!;
      expect(record.signature, 'sig2');
      expect(record.rating, 3);
      expect(record.deletedAt, isNull);
    });

    test('vergisst die Bewertungen einer entfernten ID', () async {
      final store = PublishedReviewStore(_MemorySettings());
      await store.syncFrom(
        reviews: [_review(subject, 'sig1', 4, 'gut')],
        deletions: const {},
        identity: 'aa',
      );
      await store.syncFrom(
        reviews: [_review('geo:1,1?q=B', 'sig2', 3, 'ok')],
        deletions: const {},
        identity: 'bb',
      );

      await store.forget('aa');

      expect(store.all.map((review) => review.identity), ['bb']);
      expect(store.countFor('aa'), 0);
      expect(store.countFor('bb'), 1);
    });
  });

  group('Einstellungen', () {
    Future<void> pumpSheet(
      WidgetTester tester, {
      required ReviewIdentityStore identity,
      BackupFiles files = const BrowserBackupFiles(),
      PublishedReviewStore? published,
      OwnReviewSource? source,
      Locale? locale,
      ValueChanged<Locale?>? onLocaleChanged,
      bool wikiNearby = true,
      ValueChanged<bool>? onWikiNearbyChanged,
      bool wikiNameSearch = true,
      ValueChanged<bool>? onWikiNameSearchChanged,
    }) async {
      // Das Blatt ist inzwischen länger als der Testbildschirm; sonst liegen
      // die Knöpfe unter dem Rand und taps gehen ins Leere.
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showSettings(
                  context: context,
                  identity: identity,
                  files: files,
                  published: published,
                  source: source,
                  locale: locale,
                  onLocaleChanged: onLocaleChanged,
                  wikiNearby: wikiNearby,
                  onWikiNearbyChanged: onWikiNearbyChanged,
                  wikiNameSearch: wikiNameSearch,
                  onWikiNameSearchChanged: onWikiNameSearchChanged,
                ),
                child: const Text('öffnen'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('öffnen'));
      await tester.pumpAndSettle();
    }

    Future<void> enterPassphrase(WidgetTester tester, String value) async {
      final fields = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      for (var i = 0; i < fields.evaluate().length; i++) {
        await tester.enterText(fields.at(i), value);
      }
      await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(FilledButton),
      ));
      await tester.pumpAndSettle();
    }

    Future<void> openSection(WidgetTester tester, String title) async {
      await tester.tap(find.widgetWithText(ListTile, title));
      await tester.pumpAndSettle();
    }

    testWidgets('legt einen Schlüssel an und sichert ihn', (tester) async {
      final store = ReviewIdentityStore(_MemorySettings());
      final files = _FakeBackupFiles();
      await pumpSheet(tester, identity: store, files: files);
      await openSection(tester, 'Mangrove-Bewertungen');

      expect(find.text('Kein Signaturschlüssel hinterlegt.'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Schlüssel anlegen'));
      await tester.pumpAndSettle();
      await enterPassphrase(tester, 'ein-langes-geheimnis');

      expect(store.hasIdentity, isTrue);
      expect(store.isUnlocked, isTrue);
      expect(find.text('Schlüssel angelegt.'), findsOneWidget);
      expect(
        find.text('Ohne Nickname'),
        findsOneWidget,
        reason: 'die neue ID steht in der Liste',
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Jetzt sichern'));
      await tester.pumpAndSettle();
      await enterPassphrase(tester, 'ein-langes-geheimnis');

      // „Jetzt sichern" schreibt eine Datei mit allen IDs.
      expect(files.savedName, startsWith('mangrove-ids-'));
      expect(files.savedName, endsWith('.json'));
      expect(store.needsBackup, isFalse);
    });

    testWidgets('stellt einen Schlüssel aus einer Sicherung wieder her',
        (tester) async {
      final source = ReviewIdentityStore(_MemorySettings());
      await source.create('ein-langes-geheimnis');

      final target = ReviewIdentityStore(_MemorySettings());
      final files = _FakeBackupFiles()..toPick = source.exportBackup();
      await pumpSheet(tester, identity: target, files: files);
      await openSection(tester, 'Mangrove-Bewertungen');

      await tester.tap(
        find.widgetWithText(OutlinedButton, 'Aus Sicherung wiederherstellen'),
      );
      await tester.pumpAndSettle();
      await enterPassphrase(tester, 'ein-langes-geheimnis');

      expect(target.fingerprint, source.fingerprint);
      expect(target.isUnlocked, isTrue);
      expect(target.needsBackup, isFalse);
      expect(find.text('Schlüssel wiederhergestellt.'), findsOneWidget);
    });

    testWidgets('stellt mehrere IDs aus einer Sammelsicherung wieder her',
        (tester) async {
      final first = ReviewIdentityStore(_MemorySettings());
      await first.create('ein-langes-geheimnis');
      final second = ReviewIdentityStore(_MemorySettings());
      await second.create('ein-langes-geheimnis');
      final backup = await encodeUserData(
        UserDataDocument(
          exportedAt: DateTime.utc(2026, 1, 1),
          includeSettings: false,
          identities: [...first.exportVaults(), ...second.exportVaults()],
        ),
        passphrase: 'sammel-geheimnis',
        useIsolate: false,
      );

      final target = ReviewIdentityStore(_MemorySettings());
      final files = _FakeBackupFiles()..toPick = backup;
      await pumpSheet(tester, identity: target, files: files);
      await openSection(tester, 'Mangrove-Bewertungen');

      await tester.tap(
        find.widgetWithText(OutlinedButton, 'Aus Sicherung wiederherstellen'),
      );
      await tester.pumpAndSettle();
      // Die Sammeldatei fragt nach ihrer eigenen Passphrase, nicht nach der
      // der Mangrove-ID.
      await enterPassphrase(tester, 'sammel-geheimnis');

      expect(
        target.fingerprints,
        containsAll([first.fingerprint, second.fingerprint]),
      );
      expect(find.text('2 IDs wiederhergestellt.'), findsOneWidget);
    });

    testWidgets('sperrt den Schlüssel wieder', (tester) async {
      final store = await _readyIdentity();
      await pumpSheet(tester, identity: store);
      await openSection(tester, 'Mangrove-Bewertungen');

      await tester.tap(find.widgetWithText(OutlinedButton, 'Schlüssel sperren'));
      await tester.pumpAndSettle();

      expect(store.isUnlocked, isFalse);
      expect(find.text('Schlüssel gesperrt.'), findsOneWidget);
    });

    testWidgets('erklärt die Profilbildung über den Info-Knopf',
        (tester) async {
      final store = await _readyIdentity();
      await pumpSheet(tester, identity: store);
      await openSection(tester, 'Mangrove-Bewertungen');

      await tester.tap(find.byTooltip('Was bewirkt das?'));
      await tester.pumpAndSettle();

      expect(find.text('Profilbildung verhindern'), findsWidgets);
      expect(find.textContaining('Gleicher Nickname'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'Schließen'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Gleicher Nickname'), findsNothing);
    });

    testWidgets('setzt den Nickname einer ID über das Menü', (tester) async {
      final store = await _readyIdentity();
      await pumpSheet(tester, identity: store);
      await openSection(tester, 'Mangrove-Bewertungen');

      await tester.tap(find.byTooltip('Aktionen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nickname ändern'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Ada');
      await tester.tap(find.widgetWithText(FilledButton, 'Speichern'));
      await tester.pumpAndSettle();

      expect(store.nicknameFor(store.fingerprint), 'Ada');
      expect(find.text('Nickname gespeichert.'), findsOneWidget);
      expect(
        find.textContaining('Mangrove'),
        findsWidgets,
        reason: 'der Hinweis nennt den Verwendungszweck',
      );
    });

    testWidgets('lässt den Nickname einer ID wieder leeren', (tester) async {
      final store = await _readyIdentity();
      await store.setNicknameFor(store.fingerprint, 'Ada');
      await pumpSheet(tester, identity: store);
      await openSection(tester, 'Mangrove-Bewertungen');
      expect(find.text('Ada'), findsOneWidget, reason: 'steht am Eintrag');

      await tester.tap(find.byTooltip('Aktionen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nickname ändern'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'Ada'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '');
      await tester.tap(find.widgetWithText(FilledButton, 'Speichern'));
      await tester.pumpAndSettle();

      expect(store.nicknameFor(store.fingerprint), isNull);
    });

    testWidgets('weist eine zu kurze Passphrase im Dialog zurück',
        (tester) async {
      final store = ReviewIdentityStore(_MemorySettings(),
          );
      await pumpSheet(tester, identity: store);
      await openSection(tester, 'Mangrove-Bewertungen');

      await tester.tap(find.widgetWithText(FilledButton, 'Schlüssel anlegen'));
      await tester.pumpAndSettle();
      await enterPassphrase(tester, 'kurz');

      expect(
        find.text('Mindestens ${IdentityVault.minPassphraseLength} Zeichen.'),
        findsOneWidget,
      );
      expect(store.hasIdentity, isFalse);
    });

    testWidgets('ergänzt eine Sicherung, statt die vorhandene ID zu ersetzen',
        (tester) async {
      final store = await _readyIdentity();
      final vorher = store.fingerprint;
      final other = ReviewIdentityStore(_MemorySettings(),
          );
      await other.create('ein-langes-geheimnis');
      final files = _FakeBackupFiles()..toPick = other.exportBackup();
      await pumpSheet(tester, identity: store, files: files);
      await openSection(tester, 'Mangrove-Bewertungen');

      await tester.tap(
        find.widgetWithText(OutlinedButton, 'Aus Sicherung wiederherstellen'),
      );
      await tester.pumpAndSettle();
      await enterPassphrase(tester, 'ein-langes-geheimnis');

      expect(store.identities, hasLength(2));
      expect(store.fingerprints, contains(vorher));
      expect(store.fingerprints, contains(other.fingerprint));
    });

    testWidgets('entfernt beim ID-Entfernen auch ihre veröffentlichten Bewertungen',
        (tester) async {
      final store = await _readyIdentity();
      final published = PublishedReviewStore(_MemorySettings());
      await published.syncFrom(
        reviews: [_review('geo:52.37,9.73?q=Caf%C3%A9', 'sig1', 4, 'gut')],
        deletions: const {},
        identity: store.fingerprint,
      );
      await pumpSheet(
        tester,
        identity: store,
        published: published,
      );
      await openSection(tester, 'Mangrove-Bewertungen');
      expect(published.all, hasLength(1));

      await tester.tap(find.byTooltip('Aktionen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ID entfernen').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'ID entfernen'));
      await tester.pumpAndSettle();

      expect(store.hasIdentity, isFalse);
      expect(published.all, isEmpty);
    });

    testWidgets('zeigt die Bewertungen einer ID über das Menü',
        (tester) async {
      final store = await _readyIdentity();
      final other = ReviewIdentityStore(_MemorySettings());
      await other.create('ein-langes-geheimnis');
      final published = PublishedReviewStore(_MemorySettings());
      await published.syncFrom(
        reviews: [
          _review('geo:52.37,9.73?q=Caf%C3%A9', 'sig1', 4, 'gut'),
          _review('geo:52.38,9.74?q=B%C3%A4ckerei', 'sig2', 3, 'ok'),
        ],
        deletions: const {},
        identity: store.fingerprint,
      );
      await published.syncFrom(
        reviews: [_review('geo:1,1?q=Fremdort', 'sig3', 5, 'super')],
        deletions: const {},
        identity: other.fingerprint,
      );
      await pumpSheet(tester, identity: store, published: published);
      await openSection(tester, 'Mangrove-Bewertungen');

      await tester.tap(find.byTooltip('Aktionen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bewertungen anzeigen'));
      await tester.pumpAndSettle();

      expect(find.text('Café'), findsOneWidget);
      expect(find.text('Bäckerei'), findsOneWidget);
      expect(
        find.text('Fremdort'),
        findsNothing,
        reason: 'die Bewertungen der anderen ID gehören nicht dazu',
      );
    });

    testWidgets('bricht eine offene Dateiauswahl ab', (tester) async {
      final store = await _readyIdentity();
      final files = _FakeBackupFiles()..pending = Completer<String?>();
      await pumpSheet(tester, identity: store, files: files);
      await openSection(tester, 'Mangrove-Bewertungen');

      await tester.tap(
        find.widgetWithText(OutlinedButton, 'Aus Sicherung wiederherstellen'),
      );
      // Erst den Dialog schließen lassen (hier darf nicht gesettlet werden, der
      // Fortschrittsring der Auswahl läuft weiter).
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Datei auswählen …'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Abbrechen'));
      await tester.pumpAndSettle();

      expect(find.text('Datei auswählen …'), findsNothing);
      expect(
        find.widgetWithText(OutlinedButton, 'Aus Sicherung wiederherstellen'),
        findsOneWidget,
        reason: 'die Knöpfe sind wieder da',
      );
    });

    testWidgets('füllt die Passphrase aus der Zwischenablage ein',
        (tester) async {
      const ausZwischenablage = 'aus-der-zwischenablage';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.getData') {
          return const <String, dynamic>{'text': ausZwischenablage};
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final settings = _MemorySettings();
      final store = ReviewIdentityStore(settings,
          );
      await pumpSheet(tester, identity: store);
      await openSection(tester, 'Mangrove-Bewertungen');

      await tester.tap(find.widgetWithText(FilledButton, 'Schlüssel anlegen'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Einfügen'));
      await tester.pumpAndSettle();

      // Beide Felder tragen den Text, das Anlegen geht also durch.
      await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(FilledButton),
      ));
      await tester.pumpAndSettle();

      expect(store.hasIdentity, isTrue);
      // Und wirklich mit der eingefügten Passphrase umschlossen:
      final nochmal = ReviewIdentityStore(settings,
          );
      await nochmal.load();
      await nochmal.unlock(ausZwischenablage);
      expect(nochmal.fingerprint, store.fingerprint);
    });

    testWidgets('sagt, wenn die Zwischenablage nichts hergibt', (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.getData') return null;
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final store = ReviewIdentityStore(_MemorySettings(),
          );
      await pumpSheet(tester, identity: store);
      await openSection(tester, 'Mangrove-Bewertungen');

      await tester.tap(find.widgetWithText(FilledButton, 'Schlüssel anlegen'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Einfügen'));
      await tester.pumpAndSettle();

      expect(
        find.text('Zwischenablage leer oder nicht lesbar.'),
        findsOneWidget,
      );
      expect(store.hasIdentity, isFalse);
    });

    testWidgets('unterscheidet verweigerten Zugriff von leer', (tester) async {
      // Was Flutter-Web bei fehlender Berechtigung liefert: keine Daten,
      // sondern ein Fehler des Plattformkanals.
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.getData') {
          throw PlatformException(
            code: 'paste_fail',
            message: 'Clipboard is not available in the context.',
          );
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final store = ReviewIdentityStore(_MemorySettings(),
          );
      await pumpSheet(tester, identity: store);
      await openSection(tester, 'Mangrove-Bewertungen');

      await tester.tap(find.widgetWithText(FilledButton, 'Schlüssel anlegen'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Einfügen'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('gibt die Zwischenablage nicht heraus'),
        findsOneWidget,
      );
      expect(
        find.text('Zwischenablage leer oder nicht lesbar.'),
        findsNothing,
        reason: 'ein Berechtigungsproblem ist keine leere Zwischenablage',
      );
      expect(store.hasIdentity, isFalse);
    });

    testWidgets('stellt die Sprache in den Einstellungen ein', (tester) async {
      // Höhere Fläche, sonst liegen die Sprach-Chips unter dem Rand.
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final identity = await _readyIdentity();
      Locale? chosen;
      await pumpSheet(
        tester,
        identity: identity,
        onLocaleChanged: (value) => chosen = value,
      );
      await openSection(tester, 'App');
      await openSection(tester, 'Sprache');

      expect(find.text('Sprache'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'English'));
      await tester.pumpAndSettle();

      expect(chosen, const Locale('en'));
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'English'))
            .selected,
        isTrue,
        reason: 'die Auswahl wandert mit',
      );
    });

    testWidgets('blendet den Wikipedia-Abschnitt aus', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final identity = await _readyIdentity();
      bool? chosen;
      await pumpSheet(
        tester,
        identity: identity,
        onWikiNearbyChanged: (value) => chosen = value,
      );
      await openSection(tester, 'Wikipedia');

      expect(find.text('Wikipedia in der Nähe'), findsOneWidget);
      final tile = find.widgetWithText(SwitchListTile, 'Wikipedia in der Nähe');
      expect(tester.widget<SwitchListTile>(tile).value, isTrue);

      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(chosen, isFalse);
      expect(
        tester.widget<SwitchListTile>(tile).value,
        isFalse,
        reason: 'der Schalter wandert mit',
      );
    });

    testWidgets('blendet die Namenssuche aus', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final identity = await _readyIdentity();
      bool? chosen;
      await pumpSheet(
        tester,
        identity: identity,
        onWikiNearbyChanged: (_) {},
        onWikiNameSearchChanged: (value) => chosen = value,
      );
      await openSection(tester, 'Wikipedia');

      final tile = find.widgetWithText(SwitchListTile, 'Namenssuche');
      expect(tile, findsOneWidget);
      expect(tester.widget<SwitchListTile>(tile).value, isTrue);

      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(chosen, isFalse);
    });

    testWidgets('holt die eigenen Bewertungen von Mangrove', (tester) async {
      final identity = await _readyIdentity();
      final published = PublishedReviewStore(_MemorySettings());
      final source = _FakeOwnReviews()
        ..reviews = [
          _review('geo:52.37,9.73?q=Caf%C3%A9&u=25', 'sig1', 4, 'gut'),
        ];
      await pumpSheet(
        tester,
        identity: identity,
        published: published,
        source: source,
      );
      await openSection(tester, 'Mangrove-Bewertungen');

      await tester.tap(
        find.widgetWithText(OutlinedButton, 'Eigene Bewertungen abrufen'),
      );
      await tester.pumpAndSettle();

      expect(find.text('1 Bewertung abgerufen.'), findsOneWidget);
      final record = published.forSubject('geo:52.37,9.73?q=Caf%C3%A9&u=25');
      expect(record, isNotNull);
      expect(record!.signature, 'sig1');
      expect(record.opinion, 'gut');
    });

    testWidgets('sagt, wenn es nichts abzurufen gibt', (tester) async {
      final identity = await _readyIdentity();
      await pumpSheet(
        tester,
        identity: identity,
        published: PublishedReviewStore(_MemorySettings()),
        source: _FakeOwnReviews(),
      );
      await openSection(tester, 'Mangrove-Bewertungen');

      await tester.tap(
        find.widgetWithText(OutlinedButton, 'Eigene Bewertungen abrufen'),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Keine eigenen Bewertungen bei Mangrove gefunden.'),
        findsOneWidget,
      );
    });

    testWidgets('meldet einen fehlgeschlagenen Abruf', (tester) async {
      final identity = await _readyIdentity();
      await pumpSheet(
        tester,
        identity: identity,
        published: PublishedReviewStore(_MemorySettings()),
        source: _FakeOwnReviews()..error = Exception('kein Netz'),
      );
      await openSection(tester, 'Mangrove-Bewertungen');

      await tester.tap(
        find.widgetWithText(OutlinedButton, 'Eigene Bewertungen abrufen'),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Abruf fehlgeschlagen'), findsOneWidget);
    });

    testWidgets('gliedert die Einstellungen in Kategorien', (tester) async {
      final identity = await _readyIdentity();
      await pumpSheet(
        tester,
        identity: identity,
        onLocaleChanged: (_) {},
        onWikiNearbyChanged: (_) {},
        onWikiNameSearchChanged: (_) {},
      );

      for (final title in [
        'App',
        'Mangrove-Bewertungen',
        'OpenStreetMap',
        'Wikipedia',
      ]) {
        expect(find.widgetWithText(ListTile, title), findsOneWidget);
      }

      await openSection(tester, 'App');
      for (final title in ['Sprache', 'Rechtliches']) {
        expect(find.widgetWithText(ListTile, title), findsOneWidget);
      }

      // Zurück in die Übersicht, dann in die nächste Gruppe.
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      // Der Wechsel zwischen unterschiedlich hohen Seiten ist animiert.
      expect(
        tester.widget<AnimatedSize>(find.byType(AnimatedSize)).duration,
        const Duration(milliseconds: 220),
      );

      await openSection(tester, 'Wikipedia');
      expect(
        find.widgetWithText(SwitchListTile, 'Wikipedia in der Nähe'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(SwitchListTile, 'Namenssuche'),
        findsOneWidget,
        reason: 'die Namenssuche liegt unter Wikipedia',
      );
    });

    testWidgets('bietet die Lizenzhinweise der Pakete an', (tester) async {
      final store = await _readyIdentity();
      await pumpSheet(tester, identity: store);
      await openSection(tester, 'App');
      await openSection(tester, 'Rechtliches');

      expect(
        find.widgetWithText(TextButton, 'Lizenzen der verwendeten Pakete'),
        findsOneWidget,
      );
    });
  });
}
