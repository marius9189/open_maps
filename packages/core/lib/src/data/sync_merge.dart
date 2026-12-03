import 'dart:convert';

import 'package:pointycastle/digests/sha256.dart';

import '../ids.dart';
import '../model/json_value.dart';
import '../model/place.dart';
import '../model/place_list.dart';
import '../model/poi_report.dart';
import '../review/identity_vault.dart';
import '../review/review_identity.dart';
import 'user_data.dart';

/// Der letzte gemeinsame Stand eines Geräts mit dem Sync-Ziel – als
/// Fingerabdruck, nicht als Kopie.
///
/// Je Eintrag steht hier nur `feld → Hash des Wertes`. Damit lässt sich beim
/// nächsten Lauf sagen, *wer* ein Feld geändert hat, ohne die Werte selbst
/// (und erst recht keine Bilddaten) ein zweites Mal zu speichern. Die
/// Feldnamen kommen aus `toJson()`; ein neues Feld ist automatisch dabei.
class SyncBase {
  const SyncBase({
    this.places = const {},
    this.lists = const {},
    this.reports = const {},
    this.settings = const {},
    this.identityFingerprint,
  });

  final Map<String, Map<String, String>> places;
  final Map<String, Map<String, String>> lists;
  final Map<String, String> reports;
  final Map<String, String> settings;
  final String? identityFingerprint;

  static const format = 'open-maps-sync-base';
  static const version = 1;

  factory SyncBase.of(UserDataDocument document) {
    return SyncBase(
      places: {
        for (final place in document.places) place.id: _fieldHashes(place.toJson()),
      },
      lists: {
        for (final list in document.lists) list.id: _fieldHashes(list.toJson()),
      },
      reports: {
        for (final report in document.reports)
          report.id: _hash(report.toJson()),
      },
      settings: _fieldHashes(document.settings.toJson()),
      identityFingerprint: _fingerprintOf(document.identity),
    );
  }

  Map<String, dynamic> toJson() => {
        'format': format,
        'version': version,
        'places': places,
        'lists': lists,
        'reports': reports,
        'settings': settings,
        if (identityFingerprint != null) 'identity': identityFingerprint,
      };

  /// `null`, wenn der Text kein Sync-Stand dieser App ist. Ein beschädigter
  /// Stand wird verworfen; der nächste Lauf beginnt dann ohne Basis und
  /// behandelt überlappende Einträge als Konflikt, statt blind zu überschreiben.
  static SyncBase? tryFromJson(Object? json) {
    if (json is! Map) return null;
    if (json['format'] != format || json['version'] != version) return null;
    return SyncBase(
      places: _hashMap(json['places']),
      lists: _hashMap(json['lists']),
      reports: _flatHashMap(json['reports']),
      settings: _flatHashMap(json['settings']),
      identityFingerprint: stringValue(json['identity']),
    );
  }

  static String? _fingerprintOf(Map<String, dynamic>? vault) {
    final kid = vault == null ? null : IdentityVault.kidOf(vault);
    if (kid == null) return null;
    try {
      return ReviewIdentity.fingerprintOfPem(kid);
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    }
  }
}

/// Was auf beiden Seiten verschieden geändert wurde und eine Entscheidung
/// braucht. Erst nach der Entscheidung wird geschrieben.
class SyncConflict {
  const SyncConflict({
    required this.collection,
    required this.id,
    required this.title,
    required this.field,
    this.localValue,
    this.remoteValue,
    this.localTime,
    this.remoteTime,
    this.localIsNewer = false,
  });

  final SyncCollection collection;
  final String id;

  /// Name des Ortes bzw. der Liste, damit der Dialog sagt, worum es geht.
  final String title;

  /// JSON-Schlüssel des Feldes; leer heißt: der ganze Eintrag (beide Seiten
  /// kennen ihn, aber es gibt keinen gemeinsamen Stand).
  final String field;

  final Object? localValue;
  final Object? remoteValue;
  final DateTime? localTime;
  final DateTime? remoteTime;
  final bool localIsNewer;

  /// Stabile Kennung für die Antwort der Oberfläche.
  String get key => conflictKey(id, field);
}

String conflictKey(String id, String field) => '$id\u0000$field';

enum SyncCollection { place, list, report, setting }

/// Was der Nutzer je Konflikt entschieden hat.
enum SyncChoice {
  /// Die Fassung dieses Geräts gilt.
  local,

  /// Die Fassung aus dem Sync gilt.
  remote,

  /// Beide bleiben: die neuere wird der Eintrag, die ältere eine Kopie.
  keepBoth,
}

/// Ergebnis eines Mischvorgangs. Enthält die offenen Konflikte, damit die
/// Oberfläche fragen kann, bevor irgendetwas geschrieben wird.
class SyncMergeResult {
  const SyncMergeResult({
    required this.places,
    required this.lists,
    required this.reports,
    required this.settings,
    required this.conflicts,
    required this.settingsConflicts,
    required this.placesAdded,
    required this.placesUpdated,
    required this.placesKept,
    required this.listsAdded,
    required this.listsUpdated,
    required this.listsKept,
    required this.reportsAdded,
    required this.reportsUpdated,
    required this.reportsKept,
    required this.fieldsMerged,
    required this.copies,
  });

  final List<Place> places;
  final List<PlaceList> lists;
  final List<PoiReport> reports;
  final UserSettings settings;
  final List<SyncConflict> conflicts;

  /// Einstellungen, die beide Seiten verschieden geändert haben. Hier gewinnt
  /// der lokale Wert; gemeldet wird es trotzdem.
  final List<String> settingsConflicts;

  final int placesAdded;
  final int placesUpdated;
  final int placesKept;
  final int listsAdded;
  final int listsUpdated;
  final int listsKept;
  final int reportsAdded;
  final int reportsUpdated;
  final int reportsKept;

  /// Anzahl Felder, die von der jeweils anderen Seite übernommen wurden.
  final int fieldsMerged;

  /// Angelegte Konfliktkopien („Beide behalten").
  final int copies;

  bool get hasConflicts => conflicts.isNotEmpty;
}

/// Feldweiser Drei-Wege-Abgleich zwischen diesem Gerät, dem Sync-Ziel und dem
/// letzten gemeinsamen Stand ([SyncBase]).
///
/// - Nur eine Seite weicht von der Basis ab → diese Änderung gilt.
/// - Beide weichen ab, aber verschieden → [SyncConflict]. Ohne [choices]
///   trägt das Ergebnis die neuere Fassung; geschrieben werden darf es erst
///   nach einer Entscheidung (das prüft der Aufrufer).
/// - Kein gemeinsamer Stand für einen Eintrag → ein Konflikt über den ganzen
///   Eintrag, statt Felder zu raten.
///
/// Meldungen an OSM bleiben ganz: ihre Felder (`state`, `noteId`, `sentAt`)
/// sind ein Zustandsautomat, den ein Feld-Mix in unmögliche Kombinationen
/// bringen könnte.
class SyncMerge {
  const SyncMerge._();

  static SyncMergeResult run({
    required UserDataDocument local,
    UserDataDocument? remote,
    SyncBase? base,
    Map<String, SyncChoice> choices = const {},
    String conflictCopySuffix = ' (Konflikt)',
    DateTime? now,
  }) {
    final stamp = (now ?? DateTime.now()).toUtc();
    final conflicts = <SyncConflict>[];
    final settingsConflicts = <String>[];
    var fieldsMerged = 0;

    final places = <Place>[];
    final placeState = _CollectionState();
    final mergedPlaces = _mergeEntries<Place>(
      local: local.places,
      remote: remote?.places ?? const [],
      base: base?.places ?? const {},
      idOf: (place) => place.id,
      jsonOf: (place) => place.toJson(),
      parse: Place.tryFromJson,
      collection: SyncCollection.place,
      titleOf: (place) => place.name,
      choices: choices,
      conflicts: conflicts,
      conflictCopySuffix: conflictCopySuffix,
      now: stamp,
      fieldsMerged: () => fieldsMerged++,
      state: placeState,
    );
    places.addAll(mergedPlaces);

    final lists = <PlaceList>[];
    final listState = _CollectionState();
    final mergedLists = _mergeEntries<PlaceList>(
      local: local.lists,
      remote: remote?.lists ?? const [],
      base: base?.lists ?? const {},
      idOf: (list) => list.id,
      jsonOf: (list) => list.toJson(),
      parse: PlaceList.tryFromJson,
      collection: SyncCollection.list,
      titleOf: (list) => list.name,
      choices: choices,
      conflicts: conflicts,
      conflictCopySuffix: conflictCopySuffix,
      now: stamp,
      fieldsMerged: () => fieldsMerged++,
      state: listState,
    );
    lists.addAll(mergedLists);

    final reports = _mergeReports(
      local: local.reports,
      remote: remote?.reports,
      base: base?.reports,
    );

    final settings = _mergeSettings(
      local: local.settings,
      remote: remote?.settings,
      base: base,
      conflicts: settingsConflicts,
    );

    return SyncMergeResult(
      places: places,
      lists: lists,
      reports: reports.items,
      settings: settings,
      conflicts: conflicts,
      settingsConflicts: settingsConflicts,
      placesAdded: placeState.added,
      placesUpdated: placeState.updated,
      placesKept: placeState.kept,
      listsAdded: listState.added,
      listsUpdated: listState.updated,
      listsKept: listState.kept,
      reportsAdded: reports.added,
      reportsUpdated: reports.updated,
      reportsKept: reports.kept,
      fieldsMerged: fieldsMerged,
      copies: placeState.copies + listState.copies,
    );
  }

  /// Meldungen sind ein Journal, kein Satz unabhängiger Felder: je Eintrag
  /// gewinnt die jüngere Fassung. Gelöschte Meldungen gibt es nicht.
  static _ItemsResult<PoiReport> _mergeReports({
    required List<PoiReport> local,
    List<PoiReport>? remote,
    Map<String, String>? base,
  }) {
    final remoteById = {for (final report in remote ?? const []) report.id: report};
    final localById = {for (final report in local) report.id: report};
    final ids = {...localById.keys, ...remoteById.keys};
    final items = <PoiReport>[];
    var added = 0;
    var updated = 0;
    var kept = 0;

    for (final id in ids) {
      final mine = localById[id];
      final theirs = remoteById[id];
      if (mine == null) {
        items.add(theirs!);
        added++;
        continue;
      }
      if (theirs == null) {
        items.add(mine);
        if (!(base?.containsKey(id) ?? false)) added++;
        continue;
      }
      final baseHash = base?[id];
      final mineHash = _hash(mine.toJson());
      final theirsHash = _hash(theirs.toJson());
      if (mineHash == theirsHash) {
        items.add(mine);
        kept++;
      } else if (baseHash == mineHash) {
        items.add(theirs);
        updated++;
      } else if (baseHash == theirsHash) {
        items.add(mine);
        updated++;
      } else {
        // Beide haben etwas geändert: die jüngere Fassung gilt. Ein Dialog
        // wäre hier irreführend – der Zustand der Meldung hängt zusammen.
        items.add(theirs.updatedAt.isAfter(mine.updatedAt) ? theirs : mine);
        updated++;
      }
    }
    return _ItemsResult(items, added, updated, kept);
  }

  static UserSettings _mergeSettings({
    required UserSettings local,
    UserSettings? remote,
    SyncBase? base,
    required List<String> conflicts,
  }) {
    if (remote == null) return local;
    final baseHashes = base?.settings;
    // Erster Lauf: das Sync-Ziel ist die gemeinsame Wahrheit. Sonst würde ein
    // frisches Gerät seine Vorgaben über die eingestellten Werte schieben.
    if (baseHashes == null || baseHashes.isEmpty) return remote;

    final localJson = local.toJson();
    final remoteJson = remote.toJson();
    final merged = <String, dynamic>{};
    final keys = {...localJson.keys, ...remoteJson.keys};
    for (final key in keys) {
      final localHash = _hash(localJson[key]);
      final remoteHash = _hash(remoteJson[key]);
      final baseHash = baseHashes[key] ?? _hash(null);
      final localChanged = localHash != baseHash;
      final remoteChanged = remoteHash != baseHash;

      if (localChanged && remoteChanged && localHash != remoteHash) {
        // Beide haben denselben Schlüssel anders gesetzt: der lokale Wert
        // gewinnt, gemeldet wird es. Ein Dialog für Einstellungen wäre Lärm.
        conflicts.add(key);
        if (localJson.containsKey(key)) merged[key] = localJson[key];
      } else if (remoteChanged && !localChanged) {
        if (remoteJson.containsKey(key)) merged[key] = remoteJson[key];
      } else {
        if (localJson.containsKey(key)) merged[key] = localJson[key];
      }
    }
    return UserSettings.tryFromJson(merged) ?? local;
  }

  /// Gemeinsamer Weg für Orte und Listen: Feld-Drei-Wege, Konfliktkopie.
  static List<T> _mergeEntries<T>({
    required List<T> local,
    required List<T> remote,
    required Map<String, Map<String, String>> base,
    required String Function(T) idOf,
    required Map<String, dynamic> Function(T) jsonOf,
    required T? Function(Object?) parse,
    required SyncCollection collection,
    required String Function(T) titleOf,
    required Map<String, SyncChoice> choices,
    required List<SyncConflict> conflicts,
    required String conflictCopySuffix,
    required DateTime now,
    required void Function() fieldsMerged,
    required _CollectionState state,
  }) {
    final localById = {for (final item in local) idOf(item): item};
    final remoteById = {for (final item in remote) idOf(item): item};
    final ids = {...localById.keys, ...remoteById.keys};
    final out = <T>[];

    for (final id in ids) {
      final mine = localById[id];
      final theirs = remoteById[id];
      if (mine == null) {
        out.add(theirs!);
        state.added++;
        continue;
      }
      if (theirs == null) {
        out.add(mine);
        if (base.containsKey(id)) {
          state.kept++;
        } else {
          state.added++;
        }
        continue;
      }

      final mineJson = jsonOf(mine);
      final theirsJson = jsonOf(theirs);
      final baseHashes = base[id];
      bool keepCopy = false;
      var copy = <String, dynamic>{};

      if (baseHashes == null) {
        // Beide kennen den Eintrag, aber es gibt keinen gemeinsamen Stand.
        // Felder zu raten wäre schlimmer als einmal zu fragen.
        if (_sameJson(mineJson, theirsJson)) {
          out.add(_withTimes<T>(mine, theirs, jsonOf, parse, now) ?? mine);
          state.kept++;
          continue;
        }
        final mineNewer = _updatedAt(mineJson).isAfter(_updatedAt(theirsJson)) ||
            _updatedAt(mineJson) == _updatedAt(theirsJson);
        conflicts.add(SyncConflict(
          collection: collection,
          id: id,
          title: titleOf(mine),
          field: '',
          localTime: _updatedAt(mineJson),
          remoteTime: _updatedAt(theirsJson),
          localIsNewer: mineNewer,
        ));
        final choice = choices[conflictKey(id, '')];
        final useLocal = switch (choice) {
          SyncChoice.remote => false,
          SyncChoice.local => true,
          SyncChoice.keepBoth => mineNewer,
          null => mineNewer,
        };
        if (choice == SyncChoice.keepBoth) {
          keepCopy = true;
          copy = mineNewer ? theirsJson : mineJson;
        }
        final chosen = useLocal ? mineJson : theirsJson;
        final parsed = parse(chosen);
        if (parsed != null) out.add(parsed);
        state.updated++;
      } else {
        final mergedJson = <String, dynamic>{};
        // `id` und `createdAt` sind keine Änderungen, sondern Identität.
        final skip = {'id', 'createdAt', 'updatedAt'};
        final keys = <String>{
          for (final key in mineJson.keys)
            if (!skip.contains(key)) key,
          for (final key in theirsJson.keys)
            if (!skip.contains(key)) key,
        };
        final seen = <String>{};
        for (final key in keys) {
          final localValue = mineJson[key];
          final remoteValue = theirsJson[key];
          final localHash = _hash(localValue);
          final remoteHash = _hash(remoteValue);
          final baseHash = baseHashes[key] ?? _hash(null);
          final localChanged = localHash != baseHash;
          final remoteChanged = remoteHash != baseHash;

          if (localChanged && remoteChanged && localHash != remoteHash) {
            final mineNewer = _updatedAt(mineJson).isAfter(_updatedAt(theirsJson)) ||
                _updatedAt(mineJson) == _updatedAt(theirsJson);
            conflicts.add(SyncConflict(
              collection: collection,
              id: id,
              title: titleOf(mine),
              field: key,
              localValue: localValue,
              remoteValue: remoteValue,
              localTime: _updatedAt(mineJson),
              remoteTime: _updatedAt(theirsJson),
              localIsNewer: mineNewer,
            ));
            final choice = choices[conflictKey(id, key)];
            final value = switch (choice) {
              SyncChoice.local => localValue,
              SyncChoice.remote => remoteValue,
              SyncChoice.keepBoth =>
                mineNewer ? localValue : remoteValue,
              null => mineNewer ? localValue : remoteValue,
            };
            if (choice == SyncChoice.keepBoth &&
                !seen.contains(conflictKey(id, ''))) {
              keepCopy = true;
              copy = mineNewer ? theirsJson : mineJson;
              seen.add(conflictKey(id, ''));
            }
            _put(mergedJson, key, value);
          } else if (remoteChanged && !localChanged) {
            _put(mergedJson, key, remoteValue);
            fieldsMerged();
          } else if (localChanged && !remoteChanged) {
            _put(mergedJson, key, localValue);
          } else if (localValue != null) {
            _put(mergedJson, key, localValue);
          } else if (remoteValue != null) {
            _put(mergedJson, key, remoteValue);
          }
        }

        mergedJson['id'] = id;
        mergedJson['createdAt'] = _earlier(mineJson, theirsJson, 'createdAt');
        mergedJson['updatedAt'] = _later(mineJson, theirsJson, 'updatedAt');
        final parsed = parse(mergedJson) ?? mine;
        out.add(parsed);
        if (_sameJson(mergedJson, mineJson) && _sameJson(mineJson, theirsJson)) {
          state.kept++;
        } else {
          state.updated++;
        }
      }

      if (keepCopy && !_isTombstone(copy, collection)) {
        _addCopy<T>(
          out: out,
          copy: copy,
          collection: collection,
          suffix: conflictCopySuffix,
          now: now,
          parse: parse,
        );
        state.added++;
        state.copies++;
      }
    }
    return out;
  }

  static void _put(Map<String, dynamic> json, String key, Object? value) {
    if (value == null) {
      json.remove(key);
    } else {
      json[key] = value;
    }
  }

  static bool _isTombstone(Map<String, dynamic> json, SyncCollection collection) =>
      collection == SyncCollection.place && json['deletedAt'] != null;

  static void _addCopy<T>({
    required List<T> out,
    required Map<String, dynamic> copy,
    required SyncCollection collection,
    required String suffix,
    required DateTime now,
    required T? Function(Object?) parse,
  }) {
    final stamp = now.toIso8601String();
    final name = stringValue(copy['name']) ?? '';
    final json = <String, dynamic>{
      ...copy,
      'id': newId(now: now),
      'createdAt': stamp,
      'updatedAt': stamp,
      'name': '$name$suffix',
    };
    if (collection == SyncCollection.place) {
      // Eine Kopie ist ein lebendiger Ort, auch wenn das Original gelöscht war.
      json.remove('deletedAt');
    }
    final parsed = parse(json);
    if (parsed != null) out.add(parsed);
  }

  static T? _withTimes<T>(
    T mine,
    T theirs,
    Map<String, dynamic> Function(T) jsonOf,
    T? Function(Object?) parse,
    DateTime now,
  ) {
    final mineJson = jsonOf(mine);
    final theirsJson = jsonOf(theirs);
    final json = <String, dynamic>{
      ...mineJson,
      'updatedAt': _later(mineJson, theirsJson, 'updatedAt'),
    };
    return parse(json);
  }
}

class _CollectionState {
  int added = 0;
  int updated = 0;
  int kept = 0;
  int copies = 0;
}

class _ItemsResult<T> {
  _ItemsResult(this.items, this.added, this.updated, this.kept);

  final List<T> items;
  final int added;
  final int updated;
  final int kept;
}

/// Hash eines Wertes für den Vergleich mit der Basis. 16 Hex-Zeichen reichen
/// für Änderungserkennung; es geht nicht um Geheimhaltung.
String _hash(Object? value) {
  final canonical = jsonEncode(_canonical(value));
  final digest = SHA256Digest().process(utf8.encode(canonical));
  return [
    for (var i = 0; i < 8; i++)
      digest[i].toRadixString(16).padLeft(2, '0'),
  ].join();
}

/// JSON mit sortierten Schlüsseln, damit derselbe Inhalt immer denselben Hash
/// ergibt – auch wenn eine Seite die Schlüssel anders anordnet.
Object? _canonical(Object? value) {
  if (value is Map) {
    final keys = [for (final key in value.keys) '$key']..sort();
    return {
      for (final key in keys) key: _canonical(value[key]),
    };
  }
  if (value is List) return [for (final entry in value) _canonical(entry)];
  return value;
}

bool _sameJson(Map<String, dynamic> a, Map<String, dynamic> b) =>
    _hash(a) == _hash(b);

DateTime _updatedAt(Map<String, dynamic> json) =>
    DateTime.tryParse(stringValue(json['updatedAt']) ?? '')?.toUtc() ?? epoch;

String _later(Map<String, dynamic> a, Map<String, dynamic> b, String key) {
  final left = DateTime.tryParse(stringValue(a[key]) ?? '');
  final right = DateTime.tryParse(stringValue(b[key]) ?? '');
  if (left == null) return stringValue(b[key]) ?? '';
  if (right == null) return stringValue(a[key]) ?? '';
  return (left.isAfter(right) ? a : b)[key] as String? ?? '';
}

String _earlier(Map<String, dynamic> a, Map<String, dynamic> b, String key) {
  final left = DateTime.tryParse(stringValue(a[key]) ?? '');
  final right = DateTime.tryParse(stringValue(b[key]) ?? '');
  if (left == null) return stringValue(b[key]) ?? '';
  if (right == null) return stringValue(a[key]) ?? '';
  return (left.isBefore(right) ? a : b)[key] as String? ?? '';
}

Map<String, String> _fieldHashes(Map<String, dynamic> json) => {
      for (final entry in json.entries) entry.key: _hash(entry.value),
    };

Map<String, Map<String, String>> _hashMap(Object? json) {
  if (json is! Map) return const {};
  return {
    for (final entry in json.entries)
      '${entry.key}': _flatHashMap(entry.value),
  };
}

Map<String, String> _flatHashMap(Object? json) {
  if (json is! Map) return const {};
  return {
    for (final entry in json.entries)
      if (entry.value is String) '${entry.key}': entry.value as String,
  };
}
