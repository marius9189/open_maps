import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/l10n/generated/app_localizations.dart';
import 'package:open_maps/src/app_state.dart';
import 'package:open_maps/src/places/detail_sheets.dart';
import 'package:open_maps/src/places/place_editor.dart';
import 'package:open_maps/src/reports/poi_report_store.dart';
import 'package:open_maps/src/reviews/published_review_store.dart';
import 'package:open_maps/src/storage/settings_store.dart';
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
    expect(find.byTooltip('Verkleinern'), findsOneWidget);
    expect(openDetailPoint.value, const GeoPoint(52.37, 9.73));
    // Die Höhe steht bereit, damit die Kartenknöpfe ausweichen können.
    expect(detailPanelHeight.value, isNotNull);

    // Über dem Blatt gehört das Mausrad dem Blatt, nicht der Karte.
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.byTooltip('Verkleinern')));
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
    expect(find.byTooltip('Verkleinern'), findsOneWidget);

    // Kartenbewegung: Blatt klappt auf die Kopfzeile mit Adresse zusammen.
    moving.value = false;
    await tester.pumpAndSettle();
    moving.value = true;
    await tester.pumpAndSettle();
    expect(find.byTooltip('Verkleinern'), findsNothing);
    expect(find.byTooltip('Details einblenden'), findsOneWidget);
    expect(
      find.text('Lister Meile 12, 30159 Hannover').hitTestable(),
      findsOneWidget,
    );

    // Ende der Bewegung öffnet nichts von selbst.
    moving.value = false;
    await tester.pumpAndSettle();
    expect(find.text('Bewertungen').hitTestable(), findsNothing);

    // Erst ein Tipp auf das minimierte Blatt klappt es wieder auf.
    await tester.tap(find.text('Café').first);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Verkleinern'), findsOneWidget);

    await tester.tap(find.byTooltip('Schließen'));
    await tester.pumpAndSettle();
    expect(find.text('Bewertungen'), findsNothing);
    expect(openDetailPoint.value, isNull);
    expect(detailPanelHeight.value, isNull);
  });

  // Die Knopfleiste weicht dem offenen Blatt aus, statt dahinter zu
  // verschwinden. Auf breiten Anzeigen steht sie daneben und bleibt unten.
  test('Kartenknöpfe rücken über das Detail-Blatt', () {
    expect(
      mapButtonsBottomInset(width: 360, safeBottom: 0, detailHeight: 64),
      90,
    );
    expect(mapButtonsBottomInset(width: 360, safeBottom: 0), 24);
    expect(
      mapButtonsBottomInset(width: 900, safeBottom: 0, detailHeight: 64),
      24,
    );
    expect(
      mapButtonsBottomInset(width: 360, safeBottom: 34, detailHeight: 64),
      34 + 64 + 26,
    );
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
    expect(find.byTooltip('Verkleinern'), findsOneWidget);

    await tester.tap(find.text('anlegen'));
    await tester.pumpAndSettle();
    // Detail-Blatt geschlossen ...
    expect(find.text('Bewertungen'), findsNothing);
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
    expect(find.byTooltip('Verkleinern'), findsOneWidget);

    collapseOpenDetailPanel();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Verkleinern'), findsNothing);
    expect(find.byTooltip('Details einblenden'), findsOneWidget);
    expect(find.text('Café').hitTestable(), findsOneWidget);
  });

  // Eine private Bewertung gehört zu ihrem Ort. Nach dem Speichern und einem
  // Wechsel auf einen anderen POI darf das neue Blatt nichts davon zeigen.
  testWidgets('private Bewertung bleibt bei ihrem POI', (tester) async {
    // Größere Fläche, damit das ganze Blatt sichtbar ist: sonst liegen Sterne
    // und Knopf unterhalb des Testfensters und der Tipp geht daneben.
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final store = _MemoryStore();
    final state = _stateOn(store);
    await state.init();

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
                    name: 'Café A',
                    categoryId: 'cafe',
                  ),
                  child: const Text('A öffnen'),
                ),
              ),
              Builder(
                builder: (context) => TextButton(
                  onPressed: () => showPoiDetails(
                    context: context,
                    state: state,
                    point: const GeoPoint(52.38, 9.74),
                    name: 'Bäckerei B',
                    categoryId: 'bakery',
                  ),
                  child: const Text('B öffnen'),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    // Bei A eine private Bewertung speichern.
    await tester.tap(find.text('A öffnen'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('4 Sterne'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Sehr nett');
    await tester.pump();
    final save = find.widgetWithText(FilledButton, 'Privat speichern');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(store.places, hasLength(1));

    // Blatt schließen und zu B wechseln: das neue Blatt muss leer beginnen.
    await tester.tap(find.byTooltip('Schließen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('B öffnen'));
    await tester.pumpAndSettle();

    // Leere Sterne statt eines Hinweises: keine Bewertung, keine Notiz.
    expect(find.byIcon(Icons.star_border), findsNWidgets(5));
    expect(find.text('4 von 5'), findsNothing);
    expect(find.text('Sehr nett'), findsNothing);
    expect(store.places, hasLength(1), reason: 'B hat nichts gespeichert');
  });

  // Derselbe Wechsel, aber ohne das Blatt vorher zu schließen – so tippt man
  // auf der Karte den nächsten POI an.
  testWidgets('private Bewertung bleibt beim Wechsel ohne Schließen',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final store = _MemoryStore();
    final state = _stateOn(store);
    await state.init();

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
                    name: 'Café A',
                    categoryId: 'cafe',
                  ),
                  child: const Text('A öffnen'),
                ),
              ),
              Builder(
                builder: (context) => TextButton(
                  onPressed: () => showPoiDetails(
                    context: context,
                    state: state,
                    point: const GeoPoint(52.38, 9.74),
                    name: 'Bäckerei B',
                    categoryId: 'bakery',
                  ),
                  child: const Text('B öffnen'),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.tap(find.text('A öffnen'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('4 Sterne'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Sehr nett');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Privat speichern'));
    await tester.pumpAndSettle();
    expect(store.places, hasLength(1));

    // Direkt zum nächsten POI, ohne das Blatt zu schließen.
    await tester.tap(find.text('B öffnen'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.star_border), findsNWidgets(5));
    expect(find.text('4 von 5'), findsNothing);
    expect(find.text('Sehr nett'), findsNothing);
    expect(store.places, hasLength(1), reason: 'B hat nichts gespeichert');
  });

  // Veröffentlichte und private Bewertungen stehen getrennt.
  testWidgets('trennt private von veröffentlichten Bewertungen',
      (tester) async {
    final store = _MemoryStore();
    final published = PublishedReviewStore(_MemorySettings());
    final state = _stateOn(store, published: published);
    await state.init();

    final privat = Place.create(lat: 52.37, lon: 9.73, name: 'Privat');
    await store.save(privat.copyWith(myRating: 4, note: 'nur für mich'));

    final oeffentlich = Place.create(lat: 52.38, lon: 9.74, name: 'Bäckerei');
    await store.save(oeffentlich.copyWith(myRating: 5, note: 'auch öffentlich'));
    await published.save(PublishedReview(
      subject: oeffentlich.geo.build(),
      signature: 'sig',
      rating: 5,
      opinion: 'auch öffentlich',
      publishedAt: DateTime.utc(2026, 1, 1),
    ));

    expect(state.isPublished(privat), isFalse);
    expect(state.isPublished(oeffentlich), isTrue);
    expect(
      state.privateRatingPlaces.map((p) => p.name),
      ['Privat'],
      reason: 'nur was nicht veröffentlicht ist',
    );
    expect(state.publishedReviews.map((r) => r.signature), ['sig']);
  });

  testWidgets('merken und wieder entfernen', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final store = _MemoryStore();
    // Mit Meldungsablage gibt es den Drei-Punkte-Knopf; er ist der äußerste
    // Knopf der Reihe und muss bündig am Rand stehen.
    final state = _stateOn(store, reports: PoiReportStore(_MemorySettings()));
    await state.init();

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
                name: 'Café A',
                categoryId: 'cafe',
                sourceRef: 'osm:node/1',
              ),
              child: const Text('öffnen'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('öffnen'));
    await tester.pumpAndSettle();

    // Die Knöpfe stehen rechts genau so weit vom Rand wie die Kategorie links:
    // das Blatt polstert mit 16 Punkten, und der Knopf ist ganz sichtbar.
    final body = tester.getRect(find.byType(ListView));
    final chip = tester.getRect(find.widgetWithText(Chip, 'Café'));
    final menu = tester.getRect(find.byTooltip('Weitere Aktionen'));
    expect(chip.left - body.left, closeTo(16, 0.5));
    expect(body.right - menu.right, closeTo(16, 0.5));

    // Noch nicht gemerkt: der Knopf speichert, das Blatt bleibt stehen. Das
    // Lesezeichen nennt sich im Kurzhinweis, nicht in einer Beschriftung.
    expect(find.byTooltip('Merken'), findsOneWidget);
    await tester.tap(find.byTooltip('Merken'));
    await tester.pumpAndSettle();
    expect(store.places, hasLength(1));
    expect(store.places.values.single.sourceRef, 'osm:node/1');
    expect(find.byTooltip('Merken'), findsNothing, reason: 'jetzt ist er gemerkt');

    // Danach bietet derselbe Knopf das Entfernen an. Ein POI aus OSM bleibt auf
    // der Karte stehen – hier fragt nichts nach, der Ort ist sofort weg.
    expect(find.byTooltip('Ort entfernen'), findsOneWidget);
    await tester.tap(find.byTooltip('Ort entfernen'));
    await tester.pumpAndSettle();

    expect(find.text('Ort entfernen?'), findsNothing);
    expect(
      store.places.values.where((p) => p.isDeleted).length,
      1,
      reason: 'der Ort ist als gelöscht markiert',
    );
    expect(find.byTooltip('Merken'), findsOneWidget, reason: 'wieder merken möglich');
  });

  // Ein eigener Ort verschwindet wirklich von der Karte – der einzige Fall, in
  // dem das Entfernen nachfragt.
  testWidgets('eigener Ort fragt vor dem Entfernen nach', (tester) async {
    final store = _MemoryStore();
    final own = Place.create(
      lat: 52.37,
      lon: 9.73,
      name: 'Café',
      categoryId: 'cafe',
    );
    await store.save(own);
    final state = _stateOn(store);
    await state.init();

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

    // Der POI an dieser Stelle ist der eigene Ort: er fragt nach.
    expect(find.byTooltip('Ort entfernen'), findsOneWidget);
    await tester.tap(find.byTooltip('Ort entfernen'));
    await tester.pumpAndSettle();

    expect(find.text('Ort entfernen?'), findsOneWidget);
    expect(find.textContaining('von deiner Karte genommen'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Entfernen'));
    await tester.pumpAndSettle();

    expect(store.places[own.id]!.isDeleted, isTrue);
  });

  testWidgets('Wikipedia-Abschnitt folgt der Einstellung', (tester) async {
    Future<void> open(WidgetTester tester, AppState state) async {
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
                  cameraMoving: ValueNotifier<bool>(false),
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

    await open(tester, _stateOn(_Store(), wiki: _WikiWithArticles()));
    expect(find.text('Wikipedia in der Nähe'), findsOneWidget);

    await tester.tap(find.byTooltip('Schließen'));
    await tester.pumpAndSettle();

    final off = _stateOn(_Store(), wiki: _WikiWithArticles())
      ..wikiNearby = false;
    await open(tester, off);
    expect(find.text('Wikipedia in der Nähe'), findsNothing);
  });

  testWidgets('POI-Name lässt sich kopieren', (tester) async {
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
                cameraMoving: ValueNotifier<bool>(false),
              ),
              child: const Text('öffnen'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('öffnen'));
    await tester.pumpAndSettle();

    await tester.longPress(find.text('Café').first);
    await tester.pumpAndSettle();

    expect(find.text('Name kopieren'), findsOneWidget);
  });

  testWidgets('eigener Ort lässt sich im Blatt mit Rückfrage löschen',
      (tester) async {
    final store = _MemoryStore();
    final place = Place.create(
      lat: 52.37,
      lon: 9.73,
      name: 'Test',
      categoryId: 'other',
    );
    await store.save(place);
    final state = _stateOn(store);
    await state.init();

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showPlaceDetails(
                context: context,
                state: state,
                placeId: place.id,
              ),
              child: const Text('öffnen'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('öffnen'));
    await tester.pumpAndSettle();

    // Der Knopf steht neben „Bearbeiten"; das Entfernen liegt im Menü.
    await tester.tap(find.byTooltip('Weitere Aktionen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Entfernen'));
    await tester.pumpAndSettle();
    expect(find.text('Ort entfernen?'), findsOneWidget);
    expect(find.textContaining('von deiner Karte genommen'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Entfernen'));
    await tester.pumpAndSettle();

    expect(store.places[place.id]!.isDeleted, isTrue);
  });

  // Ein gemerkter POI aus OSM verschwindet nicht von der Karte: ihn nimmt das
  // Entfernen ohne Rückfrage zurück.
  testWidgets('gemerkter OSM-Ort verschwindet ohne Rückfrage', (tester) async {
    final store = _MemoryStore();
    final place = Place.create(
      lat: 52.37,
      lon: 9.73,
      name: 'Steintor',
      categoryId: 'other',
      source: PlaceSource.osm,
      sourceRef: 'osm:node/1',
    );
    await store.save(place);
    final state = _stateOn(store);
    await state.init();

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showPlaceDetails(
                context: context,
                state: state,
                placeId: place.id,
              ),
              child: const Text('öffnen'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('öffnen'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Weitere Aktionen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Entfernen'));
    await tester.pumpAndSettle();

    expect(find.text('Ort entfernen?'), findsNothing);
    expect(store.places[place.id]!.isDeleted, isTrue);
  });

  // Das Blatt gliedert sich in Abschnitte mit demselben Kopf; Etiketten sind
  // Etiketten und Aktionen sind Knöpfe; die Quellenzeilen stehen gebündelt am
  // Ende statt zwischen dem Inhalt.
  testWidgets('Abschnitte, Etiketten und Quellen stehen geordnet',
      (tester) async {
    // Große Fläche, damit das ganze Blatt sichtbar ist.
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final store = _MemoryStore();
    final place = Place.create(
      lat: 52.37,
      lon: 9.73,
      name: 'Test',
      categoryId: 'other',
      source: PlaceSource.osm,
      sourceRef: 'osm:node/123',
    );
    await store.save(place);
    final state = _stateOn(store);
    await state.init();

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showPlaceDetails(
                context: context,
                state: state,
                placeId: place.id,
              ),
              child: const Text('öffnen'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('öffnen'));
    await tester.pumpAndSettle();

    // Ein Kopf je Abschnitt, in derselben Form.
    expect(find.text('OSM-Infos'), findsOneWidget);
    expect(find.text('Deine Bewertung'), findsOneWidget);
    expect(find.text('Bewertungen anderer'), findsOneWidget);
    expect(find.text('Quellen'), findsOneWidget);

    // Kategorie und Besuch sind Etiketten; „Bearbeiten" ist der einzige
    // sichtbare Knopf. „Auf Karte verbergen" war ein ActionChip zwischen den
    // Etiketten und liegt jetzt wie das Entfernen im Menü.
    expect(find.widgetWithText(Chip, 'Sonstiges'), findsOneWidget);
    expect(find.byType(ActionChip), findsNothing);
    expect(find.byTooltip('Bearbeiten'), findsOneWidget);
    expect(find.byTooltip('Auf Karte ausblenden'), findsNothing);

    await tester.tap(find.byTooltip('Weitere Aktionen'));
    await tester.pumpAndSettle();
    expect(find.text('Auf Karte ausblenden'), findsOneWidget);
    expect(find.text('Entfernen'), findsOneWidget);
    expect(find.text('In OSM bearbeiten'), findsOneWidget);
    // Ohne Meldungsablage gibt es den Weg in den Melde-Ablauf nicht.
    expect(find.text('Korrektur vorschlagen'), findsNothing);

    // Die Quellenzeilen stehen am Ende gebündelt, nicht mehr im Inhalt.
    expect(
      find.text('Angaben von OpenStreetMap-Mitwirkenden \u00b7 ODbL'),
      findsOneWidget,
    );
    expect(
      find.text('Quelle: Mangrove Reviews, CC BY-SA 4.0'),
      findsOneWidget,
    );
  });
}

AppState _state() => _stateOn(_Store());

AppState _stateOn(
  PlaceStore store, {
  PublishedReviewStore? published,
  WikiSource? wiki,
  PoiReportStore? reports,
}) =>
    AppState(
      store: store,
      published: published,
      reports: reports,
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
      wiki: wiki ?? _Wiki(),
    );

/// Liefert einen Artikel, damit die Einstellung sichtbar wird.
class _WikiWithArticles implements WikiSource {
  @override
  Future<List<WikiArticle>> near(
    GeoPoint point, {
    String? name,
    double radiusMeters = 600,
    int limit = 3,
    bool nameSearch = true,
    String? countryCode,
  }) async =>
      const [
        WikiArticle(
          title: 'Rathaus',
          extract: 'Einleitung.',
          url: 'https://example.org/r',
        ),
      ];
}

/// Einstellungen im Arbeitsspeicher – hier nur für die Ablage der
/// veröffentlichten Bewertungen.
class _MemorySettings implements SettingsStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

/// Speicher im Arbeitsspeicher, der wie der echte speichert und meldet.
class _MemoryStore implements PlaceStore {
  final Map<String, Place> places = {};
  final _changes = StreamController<List<Place>>.broadcast();

  @override
  Future<List<Place>> all({bool includeDeleted = false}) async =>
      places.values.toList();

  @override
  Stream<List<Place>> watch() => _changes.stream;

  @override
  Future<Place?> byId(String id) async => places[id];

  @override
  Future<void> save(Place place) async {
    places[place.id] = place;
    _changes.add(places.values.toList());
  }

  @override
  Future<void> remove(String id) async {
    // Wie der echte Speicher: ein Tombstone, keine Löschung. Der Platz bleibt
    // als gelöscht liegen.
    final existing = places[id];
    if (existing == null) return;
    places[id] = existing.copyWith(deletedAt: DateTime.now().toUtc());
    _changes.add(places.values.toList());
  }

  @override
  Future<List<PlaceList>> lists() async => const [];

  @override
  Future<void> saveList(PlaceList list) async {}

  @override
  Future<void> close() async => _changes.close();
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
    bool nameSearch = true,
    String? countryCode,
  }) async => const [];
}
