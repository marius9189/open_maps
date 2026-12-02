import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/l10n/generated/app_localizations.dart';
import 'package:open_maps/src/app_state.dart';
import 'package:open_maps/src/reports/osm_notes.dart';
import 'package:open_maps/src/reports/poi_report_store.dart';
import 'package:open_maps/src/reports/report_section.dart';
import 'package:open_maps/src/reports/report_sheet.dart';
import 'package:open_maps/src/reports/reports_page.dart';
import 'package:open_maps/src/places/place_editor.dart';
import 'package:open_maps/src/storage/settings_store.dart';
import 'package:open_maps_core/open_maps_core.dart';

class _MemorySettings implements SettingsStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

class _FakeSink implements PoiReportSink {
  final List<PoiReport> sent = [];

  @override
  Future<SentNote> send(PoiReport report, {required String locale}) async {
    sent.add(report);
    return SentNote(
      id: 5,
      url: 'https://www.openstreetmap.org/note/5',
      text: OsmNoteText.build(report, locale: locale),
    );
  }

  @override
  Future<NoteStatus?> status(PoiReport report) async => null;
}

class _Store implements PlaceStore {
  final Map<String, Place> places = {};
  final List<PlaceList> folders = [];
  final _changes = StreamController<List<Place>>.broadcast();

  @override
  Future<List<Place>> all({bool includeDeleted = false}) async =>
      places.values.toList();

  @override
  Future<Place?> byId(String id) async => places[id];

  @override
  Future<void> save(Place place) async {
    places[place.id] = place;
    _changes.add(places.values.toList());
  }

  @override
  Future<void> remove(String id) async {
    final existing = places[id];
    if (existing == null) return;
    places[id] = existing.copyWith(deletedAt: DateTime.now().toUtc());
    _changes.add(places.values.toList());
  }

  @override
  Stream<List<Place>> watch() => _changes.stream;

  @override
  Future<List<PlaceList>> lists() async => folders;

  @override
  Future<void> saveList(PlaceList list) async {}

  @override
  Future<void> close() async => _changes.close();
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
  @override
  Future<List<Review>> forSubject(String subject) async => const [];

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
      null;
}

class _Summaries implements ReviewSummarySource {
  @override
  Future<ReviewSummary?> forSubject(String subject) async => null;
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

AppState _state(PoiReportStore reports, {PlaceStore? store}) => AppState(
      store: store ?? _Store(),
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
      reports: reports,
    );

Widget _app(Widget child) => MaterialApp(
      locale: const Locale('de'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    );

void main() {
  testWidgets('ohne Meldung führt der Drei-Punkte-Knopf in den Melde-Ablauf',
      (tester) async {
    final reports = PoiReportStore(_MemorySettings(), sink: _FakeSink());
    await reports.load();

    await tester.pumpWidget(
      _app(
        PoiOsmMenu(
          state: _state(reports),
          title: 'Café',
          point: const GeoPoint(52.37, 9.73),
          osmRef: 'osm:node/1',
        ),
      ),
    );

    // Zugeklappt steht kein Eintrag da, nur der Knopf mit Kurzhinweis.
    expect(find.text('Korrektur vorschlagen'), findsNothing);

    await tester.tap(find.byTooltip('Weitere Aktionen'));
    await tester.pumpAndSettle();

    expect(find.text('Korrektur vorschlagen'), findsOneWidget);
  });

  testWidgets('Bearbeiten und Korrektur stehen im Menü', (tester) async {
    final reports = PoiReportStore(_MemorySettings(), sink: _FakeSink());
    await reports.load();

    await tester.pumpWidget(
      _app(
        PoiOsmMenu(
          state: _state(reports),
          title: 'Café',
          point: const GeoPoint(52.37, 9.73),
          osmRef: 'osm:node/1',
        ),
      ),
    );

    await tester.tap(find.byTooltip('Weitere Aktionen'));
    await tester.pumpAndSettle();

    expect(find.text('In OSM bearbeiten'), findsOneWidget);
    expect(find.text('Korrektur vorschlagen'), findsOneWidget);

    // Der Eintrag führt in das Melde-Blatt.
    await tester.tap(find.text('Korrektur vorschlagen'));
    await tester.pumpAndSettle();

    expect(find.text('Meldung an OpenStreetMap'), findsOneWidget);
  });

  testWidgets('an einer Adresse gibt es zusätzlich den Ortsvorschlag',
      (tester) async {
    final reports = PoiReportStore(_MemorySettings(), sink: _FakeSink());
    await reports.load();

    await tester.pumpWidget(
      _app(
        PoiOsmMenu(
          state: _state(reports),
          title: 'Am Marstall 19',
          point: const GeoPoint(52.373824, 9.7315587),
          osmRef: 'osm:way/1',
          suggestNewPlace: true,
          address: () async => 'Am Marstall 19, 30159 Hannover',
        ),
      ),
    );

    await tester.tap(find.byTooltip('Weitere Aktionen'));
    await tester.pumpAndSettle();

    // Korrektur am Gebäude und neuer Ort im Haus stehen beide da.
    expect(find.text('Korrektur vorschlagen'), findsOneWidget);
    await tester.tap(find.text('Ort vorschlagen'));
    await tester.pumpAndSettle();

    expect(find.text('Meldung an OpenStreetMap'), findsOneWidget);
    // Das Adressfeld ist mit der aufgelösten Adresse vorbelegt, der Name nicht.
    final address = tester.widget<TextField>(
      find.widgetWithText(TextField, 'Adresse'),
    );
    expect(address.controller?.text, 'Am Marstall 19, 30159 Hannover');
    final name = tester.widget<TextField>(
      find.widgetWithText(TextField, 'Name'),
    );
    expect(name.controller?.text, isEmpty);
  });

  testWidgets('das Melde-Blatt zeigt Vorschau und Warnung und sendet',
      (tester) async {
    final sink = _FakeSink();
    final reports = PoiReportStore(_MemorySettings(), sink: sink);
    await reports.load();
    final state = _state(reports);

    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showReportSheet(
              context: context,
              state: state,
              title: 'Café Kranz',
              point: const GeoPoint(52.37, 9.73),
              categoryId: 'cafe',
              newPlace: true,
            ),
            child: const Text('melden'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('melden'));
    await tester.pumpAndSettle();

    // Der Text, der rausgeht, steht vorher da – samt Warnung.
    expect(find.textContaining('Café Kranz'), findsWidgets);
    expect(
      find.textContaining('nicht zurücknehmen'),
      findsOneWidget,
    );
    expect(find.textContaining('amenity=cafe'), findsOneWidget);

    await tester.ensureVisible(find.text('An OpenStreetMap senden'));
    await tester.tap(find.text('An OpenStreetMap senden'));
    await tester.pumpAndSettle();

    expect(sink.sent, hasLength(1));
    expect(reports.all.single.state, PoiReportState.sent);
    expect(reports.all.single.noteId, 5);
  });

  testWidgets('Vorschlag fragt Adresse, Website, Telefon und Zeiten ab',
      (tester) async {
    final sink = _FakeSink();
    final reports = PoiReportStore(_MemorySettings(), sink: sink);
    await reports.load();
    final state = _state(reports);

    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showReportSheet(
              context: context,
              state: state,
              title: 'Café Kranz',
              point: const GeoPoint(52.37, 9.73),
              categoryId: 'cafe',
              newPlace: true,
            ),
            child: const Text('melden'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('melden'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Adresse'),
        'Lister Meile 12');
    await tester.enterText(find.widgetWithText(TextField, 'Telefon'),
        '+49 511 123');
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('An OpenStreetMap senden'));
    await tester.tap(find.text('An OpenStreetMap senden'));
    await tester.pumpAndSettle();

    final sent = sink.sent.single;
    expect(sent.attributes, {
      'addr': 'Lister Meile 12',
      'phone': '+49 511 123',
    });
    expect(reports.all.single.attributes?['addr'], 'Lister Meile 12');
  });

  testWidgets('eine vorhandene Meldung bleibt im Ortsblatt verlinkt',
      (tester) async {
    final reports = PoiReportStore(_MemorySettings(), sink: _FakeSink());
    await reports.load();
    await reports.save(
      PoiReport.create(
        kind: PoiReportKind.hours,
        title: 'Café',
        point: const GeoPoint(52.37, 9.73),
        osmRef: 'osm:node/1',
        newValue: 'Mo–Fr 8–18',
      ).copyWith(
        state: PoiReportState.sent,
        noteId: 5,
        noteUrl: 'https://www.openstreetmap.org/note/5',
      ),
    );

    await tester.pumpWidget(
      _app(
        PoiReportSection(
          state: _state(reports),
          osmRef: 'osm:node/1',
        ),
      ),
    );

    expect(find.textContaining('Gemeldet am'), findsOneWidget);
    expect(find.textContaining('Offen bei OSM'), findsOneWidget);
  });

  testWidgets('warnt vor dem Verwerfen eines ungespeicherten Ortes',
      (tester) async {
    final reports = PoiReportStore(_MemorySettings(), sink: _FakeSink());
    await reports.load();
    final state = _state(reports);

    await tester.pumpWidget(
      _app(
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
      ),
    );

    await tester.tap(find.text('anlegen'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Neuer Ort');
    await tester.pump();

    // Klick auf den dunklen Bereich neben dem Blatt: nicht einfach schließen.
    await tester.tapAt(const Offset(400, 40));
    await tester.pumpAndSettle();
    expect(find.text('Entwurf verwerfen?'), findsOneWidget);

    await tester.tap(find.text('Weiter bearbeiten'));
    await tester.pumpAndSettle();
    expect(find.text('Ort merken'), findsOneWidget);

    await tester.tapAt(const Offset(400, 40));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verwerfen'));
    await tester.pumpAndSettle();
    expect(find.text('Ort merken'), findsNothing);
  });

  testWidgets('ein aus der Suche übernommener POI wird nicht vorgeschlagen',
      (tester) async {
    final reports = PoiReportStore(_MemorySettings(), sink: _FakeSink());
    await reports.load();
    final state = _state(reports);

    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showPlaceEditor(
              context: context,
              state: state,
              point: const GeoPoint(52.37, 9.73),
              initialName: 'Café',
              initialSourceRef: 'osm:node/1',
            ),
            child: const Text('anlegen'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('anlegen'));
    await tester.pumpAndSettle();

    // Der Ort kennt seine OSM-Herkunft; ein „neuer Ort" wäre falsch.
    expect(find.text('An OSM vorschlagen …'), findsNothing);
    expect(find.text('Speichern'), findsOneWidget);
  });

  testWidgets('ein gefundener OSM-Ort öffnet kein Melde-Blatt',
      (tester) async {
    final existing = Place.create(
      lat: 52.37,
      lon: 9.73,
      name: 'Café',
      source: PlaceSource.photon,
      sourceRef: 'osm:node/1',
    );
    final store = _Store()..places[existing.id] = existing;
    final sink = _FakeSink();
    final reports = PoiReportStore(_MemorySettings(), sink: sink);
    await reports.load();
    final state = _state(reports, store: store);
    state.places = [existing];

    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showPlaceEditor(
              context: context,
              state: state,
              point: const GeoPoint(52.37, 9.73),
              initialName: 'Café',
            ),
            child: const Text('anlegen'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('anlegen'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('An OSM vorschlagen …'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('An OSM vorschlagen …'));
    await tester.pumpAndSettle();

    // Dublettenregel greift, der Ort hat OSM-Herkunft: nichts zu melden.
    expect(find.text('Meldung an OpenStreetMap'), findsNothing);
    expect(reports.all, isEmpty);
    expect(sink.sent, isEmpty);
    expect(store.places.values.single.id, existing.id);
  });

  testWidgets('Schalter in der Meldungsliste blendet den Ort aus',
      (tester) async {
    final place = Place.create(
      lat: 52.37,
      lon: 9.73,
      name: 'Neuer Ort',
      categoryId: 'cafe',
    );
    final store = _Store()..places[place.id] = place;
    final reports = PoiReportStore(_MemorySettings(), sink: _FakeSink());
    await reports.load();
    await reports.save(
      PoiReport.create(
        kind: PoiReportKind.newPlace,
        title: place.name,
        point: const GeoPoint(52.37, 9.73),
        placeId: place.id,
      ).copyWith(
        state: PoiReportState.sent,
        noteId: 5,
        noteUrl: 'https://www.openstreetmap.org/note/5',
      ),
    );
    final state = _state(reports, store: store);
    await state.init();

    await tester.pumpWidget(_app(ReportsPage(state: state)));
    await tester.pumpAndSettle();

    expect(store.places[place.id]!.hiddenOnMap, isFalse);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    // Der Schalter ist an = sichtbar; ausschalten blendet aus.
    expect(store.places[place.id]!.hiddenOnMap, isTrue);
    expect(find.textContaining('ausgeblendet'), findsOneWidget);

    // Meldung abwarten, sonst liegt sie über dem Schalter.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(store.places[place.id]!.hiddenOnMap, isFalse);
    expect(find.textContaining('eingeblendet'), findsOneWidget);
  });

  // Der Editor bietet dieselben Angaben an wie der OSM-Vorschlag – sie stehen
  // danach am Ort und sind im Vorschlag vorbelegt.
  testWidgets('der Editor nimmt Adresse, Website, Telefon und Zeiten auf',
      (tester) async {
    final store = _Store();
    final reports = PoiReportStore(_MemorySettings(), sink: _FakeSink());
    await reports.load();
    final state = _state(reports, store: store);
    await state.init();

    await tester.pumpWidget(
      _app(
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
      ),
    );
    await tester.tap(find.text('anlegen'));
    await tester.pumpAndSettle();

    expect(find.text('Weitere Angaben (optional)'), findsOneWidget);
    await tester.enterText(
        find.widgetWithText(TextField, 'Name'), 'Baba Mia');
    await tester.enterText(
        find.widgetWithText(TextField, 'Adresse'), 'Lange Laube 16');
    await tester.enterText(
        find.widgetWithText(TextField, 'Website'), 'https://baba-mia.de');
    await tester.enterText(
        find.widgetWithText(TextField, 'Telefon'), '+49 511 6049');
    await tester.enterText(
        find.widgetWithText(TextField, 'Öffnungszeiten'), 'Mo-Su 10:00-22:00');
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('An OSM vorschlagen …'));
    await tester.tap(find.text('An OSM vorschlagen …'));
    await tester.pumpAndSettle();

    // Der Vorschlag steht da und hat die Angaben schon drin.
    expect(find.text('Meldung an OpenStreetMap'), findsOneWidget);
    expect(find.text('Lange Laube 16'), findsOneWidget);
    expect(find.text('Mo-Su 10:00-22:00'), findsOneWidget);

    final saved = store.places.values.single;
    expect(saved.name, 'Baba Mia');
    expect(saved.address, 'Lange Laube 16');
    expect(saved.website, 'https://baba-mia.de');
    expect(saved.phone, '+49 511 6049');
    expect(saved.openingHours, 'Mo-Su 10:00-22:00');
    expect(saved.osmAttributes, {
      'addr': 'Lange Laube 16',
      'website': 'https://baba-mia.de',
      'phone': '+49 511 6049',
      'opening_hours': 'Mo-Su 10:00-22:00',
    });
  });

  test('Export und Import tragen Meldungen, Sichtbarkeit und OSM-Schalter',
      () async {    final reports = PoiReportStore(_MemorySettings(), sink: _FakeSink());
    await reports.load();
    await reports.save(
      PoiReport.create(
        kind: PoiReportKind.hours,
        title: 'Bäckerei',
        point: const GeoPoint(52.37, 9.73),
        osmRef: 'osm:node/1',
        newValue: 'Mo–Fr 7–18',
        message: 'seit Montag',
      ).copyWith(
        state: PoiReportState.sent,
        noteId: 7,
        noteUrl: 'https://www.openstreetmap.org/note/7',
      ),
    );

    final store = _Store();
    final hidden = Place.create(
      lat: 52.37,
      lon: 9.73,
      name: 'Neuer Ort',
    ).copyWith(hiddenOnMap: true);
    store.places[hidden.id] = hidden;

    final state = _state(reports, store: store);
    state.osmAskBeforeAnonymous = false;
    state.osmUsername = 'ada_maps';

    final document = await state.collectUserData();

    expect(document.reports.single.noteId, 7);
    expect(document.places.single.hiddenOnMap, isTrue);
    expect(document.settings.osmAskBeforeAnonymous, isFalse);
    expect(document.settings.osmUsername, 'ada_maps');
    // Zugangsmittel bleiben draußen.
    expect(jsonEncode(document.toJson()), isNot(contains('token')));

    final store2 = _Store();
    final reports2 = PoiReportStore(_MemorySettings(), sink: _FakeSink());
    await reports2.load();
    final state2 = _state(reports2, store: store2);

    final preview = await state2.previewUserData(document);
    expect(preview.merge.reportsAdded, 1);
    expect(preview.settingsChange, isTrue);

    await state2.importUserData(document);

    expect(store2.places[hidden.id]?.hiddenOnMap, isTrue);
    expect(reports2.all.single.noteId, 7);
    expect(state2.osmAskBeforeAnonymous, isFalse);
    expect(state2.osmUsername, 'ada_maps');
  });
}
