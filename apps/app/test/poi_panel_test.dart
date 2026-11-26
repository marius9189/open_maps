import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/l10n/generated/app_localizations.dart';
import 'package:open_maps/src/app_state.dart';
import 'package:open_maps/src/places/detail_sheets.dart';
import 'package:open_maps/src/places/place_editor.dart';
import 'package:open_maps_core/open_maps_core.dart';

/// Das POI-Blatt ist kein modales Sheet: keine Barriere, die Karte bleibt
/// bedienbar, das Blatt schließt nicht von selbst und klappt beim Bewegen
/// der Karte zusammen. Das X schließt es.
void main() {
  testWidgets('POI-Blatt blockiert die Karte nicht', (tester) async {
    final state = _state();
    final moving = ValueNotifier<bool>(false);
    var mapTaps = 0;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => mapTaps++,
                  child: const ColoredBox(color: Colors.white),
                ),
              ),
              Align(
                alignment: Alignment.topCenter,
                child: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showPoiDetails(
                      context: context,
                      state: state,
                      point: const GeoPoint(52.37, 9.73),
                      name: 'Café',
                      categoryId: 'cafe',
                      cameraMoving: moving,
                    ),
                    child: const Text('öffnen'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    // Die Karte fährt noch (etwa zum Suchtreffer): das Blatt öffnet trotzdem
    // groß und nicht minimiert.
    moving.value = true;
    await tester.tap(find.text('öffnen'));
    await tester.pumpAndSettle();
    expect(find.text('Merken').hitTestable(), findsOneWidget);
    expect(openDetailPoint.value, const GeoPoint(52.37, 9.73));

    // Über dem Blatt gehört das Mausrad dem Blatt, nicht der Karte.
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.text('Merken')));
    await tester.pump();
    expect(detailPanelHovered.value, isTrue);
    await mouse.moveTo(const Offset(4, 4));
    await tester.pump();
    expect(detailPanelHovered.value, isFalse);
    await mouse.removePointer();

    // Karte bedienen: Blatt bleibt offen, der Tipp kommt an der Karte an.
    await tester.tapAt(const Offset(40, 150));
    await tester.pumpAndSettle();
    expect(mapTaps, 1);
    expect(find.text('Merken'), findsOneWidget);

    // Kartenbewegung: Blatt klappt auf die Kopfzeile mit Adresse zusammen.
    moving.value = false;
    await tester.pumpAndSettle();
    moving.value = true;
    await tester.pumpAndSettle();
    expect(find.text('Merken').hitTestable(), findsNothing);
    expect(find.byTooltip('Details einblenden'), findsOneWidget);
    expect(
      find.text('Lister Meile 12, 30159 Hannover').hitTestable(),
      findsOneWidget,
    );

    // Ende der Bewegung öffnet nichts von selbst.
    moving.value = false;
    await tester.pumpAndSettle();
    expect(find.text('Merken').hitTestable(), findsNothing);

    // Erst ein Tipp auf das minimierte Blatt klappt es wieder auf.
    await tester.tap(find.text('Café').first);
    await tester.pumpAndSettle();
    expect(find.text('Merken').hitTestable(), findsOneWidget);

    await tester.tap(find.byTooltip('Schließen'));
    await tester.pumpAndSettle();
    expect(find.text('Merken'), findsNothing);
    expect(openDetailPoint.value, isNull);
  });

  // Rechtsklick auf der Karte öffnet den Editor; der liegt im Overlay unter
  // dem Detail-Blatt. Das Blatt muss deshalb schließen, sonst verdeckt es den
  // Editor.
  testWidgets('Ort anlegen schließt das offene POI-Blatt', (tester) async {
    final state = _state();

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Column(
            children: [
              Builder(
                builder: (context) => TextButton(
                  onPressed: () => showPoiDetails(
                    context: context,
                    state: state,
                    point: const GeoPoint(52.37, 9.73),
                    name: 'Café',
                    categoryId: 'cafe',
                  ),
                  child: const Text('öffnen'),
                ),
              ),
              Builder(
                builder: (context) => TextButton(
                  onPressed: () => showPlaceEditor(
                    context: context,
                    state: state,
                    point: const GeoPoint(52.37, 9.73),
                  ),
                  child: const Text('anlegen'),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.tap(find.text('öffnen'));
    await tester.pumpAndSettle();
    expect(find.text('Merken').hitTestable(), findsOneWidget);

    await tester.tap(find.text('anlegen'));
    await tester.pumpAndSettle();
    // Detail-Blatt geschlossen ...
    expect(find.text('Merken'), findsNothing);
    expect(find.byTooltip('Details einblenden'), findsNothing);
    expect(openDetailPoint.value, isNull);
    // ... und der Editor ist geöffnet.
    expect(find.text('Ort merken'), findsOneWidget);
  });

  // Eine neue Suche blendet die Trefferliste oben ein; das offene Blatt
  // minimiert sich, damit es ihr nicht im Weg steht.
  testWidgets('Minimieren klappt das offene POI-Blatt zusammen', (tester) async {
    final state = _state();

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showPoiDetails(
                context: context,
                state: state,
                point: const GeoPoint(52.37, 9.73),
                name: 'Café',
                categoryId: 'cafe',
              ),
              child: const Text('öffnen'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('öffnen'));
    await tester.pumpAndSettle();
    expect(find.text('Merken').hitTestable(), findsOneWidget);

    collapseOpenDetailPanel();
    await tester.pumpAndSettle();
    expect(find.text('Merken').hitTestable(), findsNothing);
    expect(find.byTooltip('Details einblenden'), findsOneWidget);
    expect(find.text('Café').hitTestable(), findsOneWidget);
  });
}

AppState _state() => AppState(
  store: _Store(),
  profile: const ProviderProfile(
    id: 'test',
    label: 'Test',
    style: 'https://example.invalid/style.json',
    attribution: '',
  ),
  search: _Search(),
  reviews: _Reviews(),
  details: _Details(),
  summaries: _Summaries(),
  wiki: _Wiki(),
);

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
  }) async => const SearchOutcome([]);
}

class _Reviews implements ReviewSource {
  @override
  Future<List<Review>> forSubject(String geoUri) async => const [];

  @override
  Future<List<Review>> inBounds(GeoBounds bounds) async => const [];

  @override
  DateTime? get lastFetchedAt => null;
}

class _Details implements PoiDetailsSource {
  @override
  Future<PoiDetails?> forPoi({
    required GeoPoint point,
    String? name,
    String? sourceRef,
  }) async =>
      const PoiDetails(
        street: 'Lister Meile',
        houseNumber: '12',
        postcode: '30159',
        city: 'Hannover',
      );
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
  }) async => const [];
}
