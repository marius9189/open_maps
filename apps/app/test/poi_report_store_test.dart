import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/src/reports/osm_notes.dart';
import 'package:open_maps/src/reports/poi_report_store.dart';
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
  Object? error;
  NoteStatus? noteStatus;
  int statusCalls = 0;

  @override
  Future<SentNote> send(PoiReport report, {required String locale}) async {
    final error = this.error;
    if (error != null) throw error;
    return SentNote(
      id: 99,
      url: 'https://www.openstreetmap.org/note/99',
      text: OsmNoteText.build(report, locale: locale),
    );
  }

  @override
  Future<NoteStatus?> status(PoiReport report) async {
    statusCalls++;
    return noteStatus;
  }
}

PoiReport _report() => PoiReport(
      id: 'r1',
      kind: PoiReportKind.hours,
      title: 'Bäckerei Meier',
      point: const GeoPoint(52.3712, 9.7321),
      osmRef: 'osm:node/123',
      newValue: 'Mo–Fr 07:00–18:00',
      createdAt: DateTime.utc(2026, 11, 28),
      updatedAt: DateTime.utc(2026, 11, 28),
    );

void main() {
  group('PoiReportStore', () {
    test('gesendete Meldung trägt Notiz, Text und Stand', () async {
      final settings = _MemorySettings();
      final store = PoiReportStore(settings, sink: _FakeSink());
      await store.load();

      final sent = await store.send(_report(), locale: 'de');

      expect(sent.state, PoiReportState.sent);
      expect(sent.noteId, 99);
      expect(sent.text, contains('Neue Öffnungszeiten'));
      expect(store.forPoi(osmRef: 'osm:node/123')?.noteId, 99);

      // Nach einem Neustart steht dasselbe da.
      final again = PoiReportStore(settings, sink: _FakeSink());
      await again.load();
      expect(again.all.single.noteId, 99);
    });

    test('Fehlschlag behält Text und meldet sich nicht als gesendet', () async {
      final store = PoiReportStore(
        _MemorySettings(),
        sink: _FakeSink()..error = OsmNotesException(429),
      );
      await store.load();

      await expectLater(
        store.send(_report().copyWith(text: 'vorbereitet'), locale: 'de'),
        throwsA(isA<OsmNotesException>()),
      );

      final stored = store.all.single;
      expect(stored.state, PoiReportState.failed);
      expect(stored.noteId, isNull);
      expect(stored.text, 'vorbereitet');
    });

    test('Statusabruf setzt auf geschlossen und übernimmt den Kommentar',
        () async {
      final sink = _FakeSink()
        ..noteStatus = NoteStatus(
          closed: true,
          closedAt: DateTime.utc(2026, 11, 29),
          lastComment: 'Danke, ist eingetragen.',
        );
      final store = PoiReportStore(_MemorySettings(), sink: sink);
      await store.load();
      await store.send(_report(), locale: 'de');

      final changed = await store.refreshOpen();

      expect(changed, 1);
      final stored = store.all.single;
      expect(stored.state, PoiReportState.resolved);
      expect(stored.lastComment, 'Danke, ist eingetragen.');
      expect(stored.closedAt, isNotNull);
    });

    test('Entwürfe werden nicht zum Statusabruf geschickt', () async {
      final sink = _FakeSink();
      final store = PoiReportStore(_MemorySettings(), sink: sink);
      await store.load();
      await store.save(_report());

      expect(await store.refreshOpen(), 0);
      expect(sink.statusCalls, 0);
    });

    test('frisch geprüft gilt eine Stunde, der Knopf erzwingt', () async {
      final sink = _FakeSink()..noteStatus = const NoteStatus(closed: false);
      final store = PoiReportStore(_MemorySettings(), sink: sink);
      await store.load();
      await store.send(_report(), locale: 'de');

      await store.refreshOpen();
      await store.refreshOpen();
      expect(sink.statusCalls, 1);

      await store.refreshOpen(force: true);
      expect(sink.statusCalls, 2);
    });

    test('eine Prüfung ohne Änderung meldet nichts', () async {
      final sink = _FakeSink()..noteStatus = const NoteStatus(closed: false);
      final store = PoiReportStore(_MemorySettings(), sink: sink);
      await store.load();
      await store.send(_report(), locale: 'de');

      var notifications = 0;
      store.addListener(() => notifications++);

      expect(await store.refreshOpen(), 0);
      expect(notifications, 0);
    });

    test('ein wieder geöffneter Hinweis verliert Kommentar und Schließdatum',
        () async {
      final sink = _FakeSink()
        ..noteStatus = NoteStatus(
          closed: true,
          closedAt: DateTime.utc(2026, 11, 29),
          lastComment: 'erledigt',
        );
      final store = PoiReportStore(_MemorySettings(), sink: sink);
      await store.load();
      await store.send(_report(), locale: 'de');

      await store.refreshOpen();
      expect(store.all.single.state, PoiReportState.resolved);
      expect(store.all.single.lastComment, 'erledigt');

      sink.noteStatus = const NoteStatus(closed: false);
      await store.refreshOpen(force: true);

      final reopened = store.all.single;
      expect(reopened.state, PoiReportState.sent);
      expect(reopened.lastComment, isNull);
      expect(reopened.closedAt, isNull);
    });
  });
}
