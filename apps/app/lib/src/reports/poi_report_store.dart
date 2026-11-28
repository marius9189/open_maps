import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../storage/settings_store.dart';
import 'osm_notes.dart';

/// Die eigenen Meldungen an OpenStreetMap, nach Kennung.
///
/// Ein `ChangeNotifier` wie [PublishedReviewStore]: wer schreibt, muss nichts
/// weiter melden. Der Bestand liegt als JSON in der Einstellungsablage, damit
/// er ohne Schemawechsel auskommt; in den Datenexport wandert er über
/// [UserDataDocument].
class PoiReportStore extends ChangeNotifier {
  PoiReportStore(this._settings, {PoiReportSink? sink}) : _sink = sink;

  static const storageKey = 'osm.reports';
  static const brokenKey = 'osm.reports.broken';

  final SettingsStore _settings;
  final PoiReportSink? _sink;
  final Map<String, PoiReport> _byId = {};

  Future<void> load() async {
    final raw = await _settings.read(storageKey);
    if (raw == null || raw.isEmpty) return;
    final Object? data;
    try {
      data = jsonDecode(raw);
    } on FormatException {
      // Lieber leer starten als die App blockieren; die Rohdaten bleiben zur
      // Seite gelegt, statt beim nächsten Schreiben zu verschwinden.
      await _settings.write(brokenKey, raw);
      return;
    }
    if (data is! Map) return;
    for (final entry in data.entries) {
      try {
        final report = PoiReport.tryFromJson(entry.value);
        if (report != null) _byId[entry.key.toString()] = report;
      } on TypeError {
        // Eine unlesbare Zeile kostet diese Meldung, nicht den Bestand.
      }
    }
  }

  /// Neueste zuerst.
  List<PoiReport> get all => _byId.values.toList()
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  /// Die jüngste Meldung zu diesem POI oder diesem eigenen Ort.
  PoiReport? forPoi({String? osmRef, String? placeId}) {
    PoiReport? found;
    for (final report in _byId.values) {
      final matches = (osmRef != null && report.osmRef == osmRef) ||
          (placeId != null && report.placeId == placeId);
      if (!matches) continue;
      if (found == null || report.createdAt.isAfter(found.createdAt)) {
        found = report;
      }
    }
    return found;
  }

  /// Anlegen oder überschreiben (für Entwürfe und den Import).
  Future<void> save(PoiReport report) async {
    _byId[report.id] = report;
    await _write();
  }

  Future<void> saveAll(Iterable<PoiReport> reports) async {
    if (reports.isEmpty) return;
    for (final report in reports) {
      _byId[report.id] = report;
    }
    await _write();
  }

  /// Sendet eine Meldung und hält das Ergebnis fest. Der Text wird mit
  /// gespeichert: ohne ihn ließe sich ein Fehlschlag nicht wiederholen.
  Future<PoiReport> send(PoiReport report, {required String locale}) async {
    final sink = _sink;
    if (sink == null) throw OsmNotesException(0);

    _byId[report.id] = report.copyWith(state: PoiReportState.draft);
    await _write();
    try {
      final note = await sink.send(report, locale: locale);
      final sent = report.copyWith(
        text: note.text,
        noteId: note.id,
        noteUrl: note.url,
        state: PoiReportState.sent,
        sentAt: DateTime.now().toUtc(),
        updatedAt: DateTime.now().toUtc(),
      );
      _byId[report.id] = sent;
      await _write();
      return sent;
    } on Object {
      final failed = report.copyWith(
        state: PoiReportState.failed,
        updatedAt: DateTime.now().toUtc(),
      );
      _byId[report.id] = failed;
      await _write();
      rethrow;
    }
  }

  /// Wie lange ein abgerufener Stand gilt. Öffnen der Liste fragt nur, was
  /// älter ist; der Knopf „Status prüfen" geht mit [force] daran vorbei.
  static const refreshAfter = Duration(hours: 1);

  /// Holt den Stand für alles, was unterwegs ist. Gibt zurück, wie viele
  /// Meldungen sich geändert haben.
  ///
  /// Die Abfragen laufen parallel, damit ein hängender Server die Seite nicht
  /// um zwölf Sekunden je Meldung verlängert. Geschrieben wird auch der
  /// Zeitstempel einer unveränderten Prüfung (sonst liefe der Cache nie ab);
  /// gemeldet wird nur, wenn sich etwas geändert hat – sonst lädt jedes Öffnen
  /// der Liste die Kartenquellen neu.
  Future<int> refreshOpen({bool force = false}) async {
    final sink = _sink;
    if (sink == null) return 0;
    final now = DateTime.now().toUtc();
    final due = _byId.values.where((report) {
      if (report.noteId == null || report.state == PoiReportState.draft) {
        return false;
      }
      if (force) return true;
      final checked = report.lastCheckedAt;
      return checked == null || now.difference(checked) >= refreshAfter;
    }).toList();
    if (due.isEmpty) return 0;

    final results = await Future.wait(
      due.map((report) async =>
          (report: report, status: await sink.status(report))),
    );

    var changed = 0;
    for (final result in results) {
      final status = result.status;
      if (status == null) continue;
      final next = result.report.copyWith(
        state: status.closed
            ? PoiReportState.resolved
            : PoiReportState.sent,
        closedAt: status.closed ? (status.closedAt ?? now) : null,
        lastCheckedAt: now,
        lastComment: status.lastComment,
      );
      if (next.state != result.report.state ||
          next.lastComment != result.report.lastComment ||
          next.closedAt != result.report.closedAt) {
        changed++;
      }
      _byId[result.report.id] = next;
    }
    await _write(notify: changed > 0);
    return changed;
  }

  /// Alles vergessen – nur für den Import mit anderem Stand gedacht.
  Future<void> clear() async {
    _byId.clear();
    await _settings.write(storageKey, '');
    notifyListeners();
  }

  Future<void> _write({bool notify = true}) async {
    await _settings.write(
      storageKey,
      jsonEncode({
        for (final entry in _byId.entries) entry.key: entry.value.toJson(),
      }),
    );
    if (notify) notifyListeners();
  }
}
