import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_maps/l10n/generated/app_localizations.dart';
import 'package:open_maps/src/app_state.dart';
import 'package:open_maps/src/places/publish_review.dart';
import 'package:open_maps/src/reviews/published_review_store.dart';
import 'package:open_maps/src/reviews/review_identity_store.dart';
import 'package:open_maps/src/reviews/review_subject.dart';
import 'package:open_maps/src/storage/settings_store.dart';
import 'package:open_maps_core/open_maps_core.dart';

class _MemorySettings implements SettingsStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

class _Store implements PlaceStore {
  @override
  Future<List<Place>> all({bool includeDeleted = false}) async => const [];

  @override
  Stream<List<Place>> watch() => const Stream.empty();

  @override
  Future<Place?> byId(String id) async => null;

  @override
  Future<void> save(Place place) async {}

  @override
  Future<void> remove(String id) async {}

  @override
  Future<List<PlaceList>> lists() async => const [];

  @override
  Future<void> saveList(PlaceList list) async {}

  @override
  Future<void> close() async {}
}

class _Search implements SearchProvider {
  @override
  Future<SearchOutcome> search(
    String query, {
    GeoPoint? near,
    int limit = 10,
    GeoBounds? within,
    List<String>? tags,
  }) async =>
      const SearchOutcome([]);
}

class _Reviews implements ReviewSource {
  List<Review> nearby = const [];
  int calls = 0;

  @override
  Future<List<Review>> forSubject(String geoUri) async => const [];

  @override
  Future<List<Review>> inBounds(GeoBounds bounds) async {
    calls++;
    return nearby;
  }

  @override
  DateTime? get lastFetchedAt => null;
}

class _Details implements PoiDetailsSource {
  PoiDetails? value;

  _Details([this.value]);

  @override
  Future<PoiDetails?> forPoi({
    required GeoPoint point,
    String? name,
    String? sourceRef,
  }) async =>
      value;
}

class _Summaries implements ReviewSummarySource {
  @override
  Future<ReviewSummary?> forSubject(String geoUri) async => null;
}

class _Wiki implements WikiSource {
  @override
  Future<List<WikiArticle>> near(
    GeoPoint point, {
    String? name,
    double radiusMeters = 600,
    int limit = 3,
    bool nameSearch = true,
    String? countryCode,
  }) async =>
      const [];
}

AppState _state({
  required PoiDetailsSource details,
  ReviewSource? reviews,
  PublishedReviewStore? published,
  ReviewIdentityStore? identity,
}) =>
    AppState(
      store: _Store(),
      profile: const ProviderProfile(
        id: 'test',
        label: 'Test',
        style: 'https://example.invalid/style.json',
        attribution: '',
      ),
      search: _Search(),
      reviews: reviews ?? _Reviews(),
      details: details,
      summaries: _Summaries(),
      wiki: _Wiki(),
      published: published,
      identity: identity,
    );

Map<String, dynamic> _payloadOf(String jwt) {
  final part = jwt.split('.')[1];
  final padded = part + '=' * ((4 - part.length % 4) % 4);
  return jsonDecode(utf8.decode(base64Url.decode(padded)))
      as Map<String, dynamic>;
}

Future<ReviewIdentityStore> _identity() async {
  final store = ReviewIdentityStore(
    _MemorySettings(),
    iterations: IdentityVault.minIterations,
  );
  await store.create('ein-langes-geheimnis');
  await store.markBackedUp();
  return store;
}

Widget _app(Widget child) => MaterialApp(
      locale: const Locale('de'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

void main() {
  group('resolveReviewSubject', () {
    test('Kachelpunkt und Suchtreffer ergeben dasselbe POI-Subjekt', () async {
      final details = _Details(
        const PoiDetails(
          name: 'Café Central',
          lat: 52.3701,
          lon: 9.7301,
          osmType: 'node',
          osmId: 1,
        ),
      );
      final tap = await resolveReviewSubject(
        details: details,
        point: const GeoPoint(52.3700, 9.7300),
        name: 'Café Central',
        sourceRef: 'osm:4711',
      );
      final search = await resolveReviewSubject(
        details: details,
        point: const GeoPoint(52.3706, 9.7306),
        name: 'café central',
      );
      expect(tap.osmRef, 'osm:node/1');
      expect(tap.uri, search.uri);
      expect(tap.uri, contains('52.3701,9.7301'));
      expect(tap.uri, contains('Caf%C3%A9%20Central'));
    });

    test('ohne POI bleibt der übergebene Punkt', () async {
      final details = _Details();
      final subject = await resolveReviewSubject(
        details: details,
        point: const GeoPoint(52.37, 9.73),
        name: 'Café',
      );
      expect(subject.osmRef, isNull);
      expect(subject.uri, 'geo:52.37,9.73?q=Caf%C3%A9&u=25');
    });

    test('ein POI mit anderem Namen wird nicht übernommen', () async {
      final details = _Details(
        const PoiDetails(
          name: 'Ganz anderer Laden',
          lat: 52.3701,
          lon: 9.7301,
          osmType: 'node',
          osmId: 2,
        ),
      );
      final subject = await resolveReviewSubject(
        details: details,
        point: const GeoPoint(52.37, 9.73),
        name: 'Café',
      );
      expect(subject.osmRef, isNull);
      expect(subject.uri, 'geo:52.37,9.73?q=Caf%C3%A9&u=25');
    });
  });

  group('PublishedReviewStore.forPlace', () {
    test(
      'findet eine Bewertung mit anderer Schreibweise in der Nähe',
      () async {
        final store = PublishedReviewStore(_MemorySettings());
        await store.save(
          PublishedReview(
            subject: 'geo:52.3701,9.7301?q=REWE%20City&u=25',
            signature: 'sig',
            rating: 4,
            publishedAt: DateTime.utc(2026),
          ),
        );
        expect(
          store.forPlace(const GeoPoint(52.3702, 9.7302), 'REWE'),
          isNotNull,
        );
        expect(
          store.forPlace(const GeoPoint(52.39, 9.73), 'REWE'),
          isNull,
          reason: 'zu weit weg',
        );
      },
    );

    test('ein abweichender Name muss enger liegen', () async {
      final store = PublishedReviewStore(_MemorySettings());
      await store.save(
        PublishedReview(
          subject: 'geo:52.3704,9.7304?q=REWE%20City&u=25',
          signature: 'sig',
          rating: 4,
          publishedAt: DateTime.utc(2026),
        ),
      );
      // rund 45 m: gleicher Name wäre es, der andere nicht.
      expect(store.forPlace(const GeoPoint(52.37, 9.73), 'REWE'), isNull);
    });
  });

  group('PublishReviewSection: Zuordnung', () {
    testWidgets('Kachel-POI wird dem OSM-Objekt zugeordnet', (tester) async {
      final identity = await _identity();
      final published = PublishedReviewStore(_MemorySettings());
      final details = _Details(
        const PoiDetails(
          name: 'Café Central',
          lat: 52.3701,
          lon: 9.7301,
          osmType: 'node',
          osmId: 1,
        ),
      );
      String? submitted;
      final client = MockClient((request) async {
        submitted = request.body;
        return http.Response('Review is in the database.', 200);
      });

      await tester.pumpWidget(
        _app(
          PublishReviewSection(
            place: Place.create(
              lat: 52.37,
              lon: 9.73,
              name: 'Café Central',
              source: PlaceSource.osm,
            ),
            state: _state(details: details, published: published),
            identity: identity,
            published: published,
            client: client,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Name des Ortes'),
        findsNothing,
        reason: 'der OSM-POI liefert den Namen',
      );
      expect(
        find.text('Wird dem OSM-POI „Café Central“ zugeordnet.'),
        findsOneWidget,
      );

      await tester.tap(find.byIcon(Icons.star_border).last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Veröffentlichen'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, 'Einverstanden, veröffentlichen'),
      );
      await tester.pumpAndSettle();

      expect(submitted, isNotNull);
      expect(
        _payloadOf(submitted!)['sub'],
        'geo:52.3701,9.7301?q=Caf%C3%A9%20Central&u=25',
      );
    });

    testWidgets('vorhandene eigene Bewertung wird bearbeitet statt neu', (
      tester,
    ) async {
      final identity = await _identity();
      final published = PublishedReviewStore(_MemorySettings());
      await published.save(
        PublishedReview(
          subject: 'geo:52.3702,9.7302?q=Caf%C3%A9&u=25',
          signature: 'sig',
          rating: 4,
          publishedAt: DateTime.utc(2026),
        ),
      );

      await tester.pumpWidget(
        _app(
          PublishReviewSection(
            place: Place.create(lat: 52.37, lon: 9.73, name: 'Café'),
            state: _state(details: _Details(), published: published),
            identity: identity,
            published: published,
            client: MockClient((request) async => http.Response('', 200)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.widgetWithText(FilledButton, 'Veröffentlichen'),
        findsNothing,
      );
      expect(find.widgetWithText(FilledButton, 'Bearbeiten'), findsOneWidget);
    });

    testWidgets('fremde Bewertung wird als Ziel angeboten', (tester) async {
      final identity = await _identity();
      final published = PublishedReviewStore(_MemorySettings());
      final reviews = _Reviews()
        ..nearby = [
          Review(
            id: 'fremd',
            subject: 'geo:52.3702,9.7302?q=Caf%C3%A9%20Central&u=25',
            rating: 4,
            createdAt: DateTime.utc(2026),
          ),
        ];
      String? submitted;
      final client = MockClient((request) async {
        submitted = request.body;
        return http.Response('Review is in the database.', 200);
      });

      await tester.pumpWidget(
        _app(
          PublishReviewSection(
            place: Place.create(lat: 52.37, lon: 9.73, name: 'Café'),
            state: _state(
              details: _Details(),
              reviews: reviews,
              published: published,
            ),
            identity: identity,
            published: published,
            client: client,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.star_border).last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Veröffentlichen'));
      await tester.pumpAndSettle();

      expect(find.text('Dort veröffentlichen'), findsOneWidget);
      await tester.tap(
        find.widgetWithText(FilledButton, 'Dort veröffentlichen'),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, 'Einverstanden, veröffentlichen'),
      );
      await tester.pumpAndSettle();

      expect(
        _payloadOf(submitted!)['sub'],
        'geo:52.3702,9.7302?q=Caf%C3%A9%20Central&u=25',
      );
    });
  });
}
