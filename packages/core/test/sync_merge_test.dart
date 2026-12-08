import 'dart:convert';

import 'package:open_maps_core/open_maps_core.dart';
import 'package:test/test.dart';

Place _place(
  String id, {
  String name = 'Ort',
  int? rating,
  String? note,
  bool visited = false,
  DateTime? updatedAt,
  DateTime? deletedAt,
}) {
  final at = updatedAt ?? DateTime.utc(2026, 1, 1);
  return Place(
    id: id,
    lat: 52.37,
    lon: 9.73,
    name: name,
    myRating: rating,
    note: note,
    visited: visited,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: at,
    deletedAt: deletedAt,
  );
}

PlaceList _list(String id, {String name = 'Liste', DateTime? updatedAt}) {
  final at = updatedAt ?? DateTime.utc(2026, 1, 1);
  return PlaceList(id: id, name: name, createdAt: at, updatedAt: at);
}

UserDataDocument _doc({
  List<Place> places = const [],
  List<PlaceList> lists = const [],
  List<PoiReport> reports = const [],
  UserSettings settings = const UserSettings(),
}) =>
    UserDataDocument(
      exportedAt: DateTime.utc(2026, 1, 1),
      places: places,
      lists: lists,
      reports: reports,
      settings: settings,
    );

void main() {
  group('SyncMerge', () {
    test('vereinigt getrennte Einträge ohne Konflikt', () {
      final base = SyncBase.of(_doc(places: [_place('a')]));
      final local = _doc(places: [
        _place('a'),
        _place('b', updatedAt: DateTime.utc(2026, 1, 2)),
      ]);
      final remote = _doc(places: [
        _place('a'),
        _place('c', updatedAt: DateTime.utc(2026, 1, 3)),
      ]);

      final merged = SyncMerge.run(local: local, remote: remote, base: base);

      expect(merged.conflicts, isEmpty);
      expect(merged.places.map((p) => p.id).toSet(), {'a', 'b', 'c'});
      expect(merged.placesAdded, 2);
    });

    test('führt Änderungen an verschiedenen Feldern zusammen', () {
      final base = SyncBase.of(_doc(places: [_place('a', rating: 3, note: 'gut')]));
      final local = _doc(places: [
        _place('a', rating: 5, note: 'gut',
            updatedAt: DateTime.utc(2026, 1, 2)),
      ]);
      final remote = _doc(places: [
        _place('a', rating: 3, note: 'sehr gut und ruhig',
            updatedAt: DateTime.utc(2026, 1, 3)),
      ]);

      final merged = SyncMerge.run(local: local, remote: remote, base: base);

      expect(merged.conflicts, isEmpty);
      final place = merged.places.single;
      expect(place.myRating, 5);
      expect(place.note, 'sehr gut und ruhig');
      expect(place.updatedAt, DateTime.utc(2026, 1, 3));
      expect(merged.fieldsMerged, 1);
    });

    test('meldet dasselbe Feld als Konflikt und nimmt ohne Wahl die neuere', () {
      final base = SyncBase.of(_doc(places: [_place('a', note: 'gut')]));
      final local = _doc(places: [
        _place('a', note: 'lokal', updatedAt: DateTime.utc(2026, 1, 2)),
      ]);
      final remote = _doc(places: [
        _place('a', note: 'server', updatedAt: DateTime.utc(2026, 1, 3)),
      ]);

      final merged = SyncMerge.run(local: local, remote: remote, base: base);

      expect(merged.conflicts, hasLength(1));
      final conflict = merged.conflicts.single;
      expect(conflict.field, 'note');
      expect(conflict.localValue, 'lokal');
      expect(conflict.remoteValue, 'server');
      expect(conflict.localIsNewer, isFalse);
      expect(merged.places.single.note, 'server');

      final mine = SyncMerge.run(
        local: local,
        remote: remote,
        base: base,
        choices: {conflict.key: SyncChoice.local},
      );
      expect(mine.conflicts, hasLength(1));
      expect(mine.places.single.note, 'lokal');
    });

    test('behält bei „beide" die unterlegene Fassung als Kopie', () {
      final base = SyncBase.of(_doc(places: [_place('a', name: 'Café', note: 'gut')]));
      final local = _doc(places: [
        _place('a', name: 'Café', note: 'lokal',
            updatedAt: DateTime.utc(2026, 1, 2)),
      ]);
      final remote = _doc(places: [
        _place('a', name: 'Café', note: 'server',
            updatedAt: DateTime.utc(2026, 1, 3)),
      ]);

      final merged = SyncMerge.run(
        local: local,
        remote: remote,
        base: base,
        choices: {
          conflictKey('a', 'note'): SyncChoice.keepBoth,
        },
        conflictCopySuffix: ' (Konflikt)',
      );

      expect(merged.places, hasLength(2));
      final primary =
          merged.places.firstWhere((place) => place.id == 'a');
      final copy = merged.places.firstWhere((place) => place.id != 'a');
      expect(primary.note, 'server');
      expect(copy.name, 'Café (Konflikt)');
      expect(copy.note, 'lokal');
    });

    test('ohne gemeinsamen Stand fragt der ganze Eintrag', () {
      final local = _doc(places: [
        _place('a', note: 'lokal', updatedAt: DateTime.utc(2026, 1, 2)),
      ]);
      final remote = _doc(places: [
        _place('a', note: 'server', updatedAt: DateTime.utc(2026, 1, 3)),
      ]);

      final merged = SyncMerge.run(local: local, remote: remote);

      expect(merged.conflicts, hasLength(1));
      expect(merged.conflicts.single.field, isEmpty);
      final chosen = SyncMerge.run(
        local: local,
        remote: remote,
        choices: {conflictKey('a', ''): SyncChoice.remote},
      );
      expect(chosen.places.single.note, 'server');
      expect(chosen.conflicts, hasLength(1));
    });

    test('Löschen ist ein Feld: Grabstein und Notiz überleben zusammen', () {
      final base = SyncBase.of(_doc(places: [_place('a', note: 'gut')]));
      final local = _doc(places: [
        _place('a', note: 'gut',
            updatedAt: DateTime.utc(2026, 1, 2),
            deletedAt: DateTime.utc(2026, 1, 2)),
      ]);
      final remote = _doc(places: [
        _place('a', note: 'neue Notiz', updatedAt: DateTime.utc(2026, 1, 3)),
      ]);

      final merged = SyncMerge.run(local: local, remote: remote, base: base);

      expect(merged.conflicts, isEmpty);
      expect(merged.places.single.isDeleted, isTrue);
      expect(merged.places.single.note, 'neue Notiz');
    });

    test('unveränderte Einträge bleiben ohne Konflikt', () {
      final document = _doc(places: [_place('a')], lists: [_list('l')]);
      final merged = SyncMerge.run(
        local: document,
        remote: document,
        base: SyncBase.of(document),
      );

      expect(merged.conflicts, isEmpty);
      expect(merged.placesKept, 1);
      expect(merged.listsKept, 1);
      expect(merged.places.single.id, 'a');
    });

    test('Listen werden wie Orte gemischt', () {
      final base = SyncBase.of(_doc(lists: [_list('l', name: 'Alt')]));
      final local = _doc(lists: [
        _list('l', name: 'Neu', updatedAt: DateTime.utc(2026, 1, 2)),
      ]);
      final remote = _doc(lists: [
        _list('l', name: 'Alt', updatedAt: DateTime.utc(2026, 1, 3)),
      ]);

      final merged = SyncMerge.run(local: local, remote: remote, base: base);

      expect(merged.conflicts, isEmpty);
      expect(merged.lists.single.name, 'Neu');
    });

    test('Meldungen bleiben ganz: die jüngere Fassung gewinnt', () {
      PoiReport report(String state, String comment, DateTime at) => PoiReport(
            id: 'r',
            kind: PoiReportKind.hours,
            title: 'Bäckerei',
            point: const GeoPoint(52.37, 9.73),
            noteId: 42,
            state: state == 'sent' ? PoiReportState.sent : PoiReportState.resolved,
            lastComment: comment,
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: at,
          );
      final base = SyncBase.of(_doc(reports: [
        report('sent', 'alt', DateTime.utc(2026, 1, 1)),
      ]));
      final local = _doc(reports: [
        report('resolved', 'lokal', DateTime.utc(2026, 1, 2)),
      ]);
      final remote = _doc(reports: [
        report('sent', 'server', DateTime.utc(2026, 1, 3)),
      ]);

      final merged = SyncMerge.run(local: local, remote: remote, base: base);

      expect(merged.conflicts, isEmpty);
      expect(merged.reports.single.lastComment, 'server');
      expect(merged.reports.single.state, PoiReportState.sent);
    });
  });

  group('SyncMerge Einstellungen', () {
    test('erster Lauf übernimmt die Einstellungen des Sync-Ziels', () {
      final local = _doc(settings: const UserSettings(locale: 'en'));
      final remote = _doc(
        settings: const UserSettings(locale: 'de', wikiNearby: false),
      );

      final merged = SyncMerge.run(local: local, remote: remote);

      expect(merged.settings.locale, 'de');
      expect(merged.settings.wikiNearby, isFalse);
    });

    test('mischt je Schlüssel und meldet echte Doppeländerungen', () {
      final agreed = _doc(
        settings: const UserSettings(locale: 'de', osmUsername: 'Ada'),
      );
      final local = _doc(
        settings: const UserSettings(
          locale: 'de',
          osmUsername: 'Grace',
          wikiNearby: false,
        ),
      );
      final remote = _doc(
        settings: const UserSettings(
          locale: 'en',
          osmUsername: 'Ada',
          wikiNearby: true,
        ),
      );

      final merged = SyncMerge.run(
        local: local,
        remote: remote,
        base: SyncBase.of(agreed),
      );

      expect(merged.settings.locale, 'en');
      expect(merged.settings.osmUsername, 'Grace');
      expect(merged.settings.wikiNearby, isFalse);
      expect(merged.settingsConflicts, isEmpty);

      final both = SyncMerge.run(
        local: local,
        remote: _doc(
          settings: const UserSettings(locale: 'de', osmUsername: 'Linus'),
        ),
        base: SyncBase.of(agreed),
      );
      expect(both.settings.osmUsername, 'Grace');
      expect(both.settingsConflicts, contains('osmUsername'));
    });
  });

  group('SyncBase', () {
    test('Fingerabdruck überlebt den Weg durch JSON', () {
      final document = _doc(
        places: [_place('a', note: 'gut')],
        lists: [_list('l')],
        settings: const UserSettings(locale: 'de'),
      );
      final restored = SyncBase.tryFromJson(
        jsonDecode(jsonEncode(SyncBase.of(document).toJson())),
      );

      expect(restored, isNotNull);
      expect(restored!.places.keys, ['a']);
      expect(restored.places['a']!.keys, contains('note'));
      expect(restored.settings, isNotEmpty);
    });

    test('fremder Inhalt ist keine Basis', () {
      expect(SyncBase.tryFromJson({'format': 'anderes'}), isNull);
      expect(SyncBase.tryFromJson('kein json'), isNull);
    });
  });
}
