import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:open_maps_core/open_maps_core.dart';

import '../config/services.dart';
import '../osm/osm_endpoints.dart';

/// Was nach dem Absenden einer Meldung feststeht.
class SentNote {
  const SentNote({required this.id, required this.url, required this.text});

  final int id;
  final String url;
  final String text;
}

/// Stand einer OSM-Notiz: offen oder geschlossen, mit dem letzten Kommentar.
class NoteStatus {
  const NoteStatus({required this.closed, this.closedAt, this.lastComment});

  final bool closed;
  final DateTime? closedAt;
  final String? lastComment;
}

/// Der Weg, auf dem eine Meldung rausgeht. Heute eine OSM-Notiz; später kann
/// hier der eigene Bestand stehen, ohne dass die Oberfläche sich ändert.
abstract class PoiReportSink {
  Future<SentNote> send(PoiReport report, {required String locale});

  Future<NoteStatus?> status(PoiReport report);
}

class OsmNotesException implements Exception {
  OsmNotesException(this.statusCode);

  final int statusCode;

  /// 429 heißt: zu viele Notizen von dieser Adresse. Der Text bleibt erhalten
  /// und lässt sich später erneut senden.
  bool get rateLimited => statusCode == 429;

  @override
  String toString() => 'OSM-Notiz fehlgeschlagen (HTTP $statusCode)';
}

/// OSM hat mit Erfolg geantwortet, aber keine Notizkennung geliefert – etwa
/// eine Zwischenseite eines Proxys. Das ist kein HTTP-Fehler; im Log soll es
/// deshalb auch nicht wie einer aussehen.
class OsmNotesProtocolException implements Exception {
  const OsmNotesProtocolException();

  @override
  String toString() => 'OSM-Antwort ohne Notizkennung';
}

/// Schreibt Meldungen als Notiz bei OpenStreetMap.
///
/// Anonym, sofern kein Token vorliegt; mit Token unter dem eigenen Konto.
/// Notizen sind Mensch-zu-Mensch: kein automatischer Versand, kein Stapel.
class OsmNotes implements PoiReportSink {
  OsmNotes({
    required this.services,
    http.Client? client,
    String? Function()? token,
  })  : _client = client ?? http.Client(),
        _token = token ?? (() => null);

  /// Adressen zur Laufzeit lesen: ein Wechsel in den Einstellungen wirkt
  /// sofort auf Meldungen, Status und Notizlinks.
  final Services services;

  OsmEndpoints get endpoints => services.osm;

  final http.Client _client;
  final String? Function() _token;

  /// Lesen braucht keine Anmeldung. Das Token geht nur mit, wenn es etwas
  /// bewirkt (Anlegen einer Notiz) – least privilege, und es landet nicht in
  /// Anfragen an Endpunkte, die es nicht brauchen.
  Map<String, String> get _readHeaders => {'Accept': 'application/json'};

  Map<String, String> get _writeHeaders => {
        ..._readHeaders,
        if (_token() != null) 'Authorization': 'Bearer ${_token()}',
      };

  @override
  Future<SentNote> send(PoiReport report, {required String locale}) async {
    final text = OsmNoteText.build(report, locale: locale);
    final response = await _client.post(
      endpoints.notesUri(),
      headers: {
        ..._writeHeaders,
        'Content-Type': 'application/x-www-form-urlencoded',
      },
      body: {
        'lat': report.point.lat.toStringAsFixed(6),
        'lon': report.point.lon.toStringAsFixed(6),
        'text': text,
      },
    ).timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      throw OsmNotesException(response.statusCode);
    }
    final id = _noteId(response.body);
    if (id == null) throw const OsmNotesProtocolException();
    return SentNote(
      id: id,
      url: endpoints.noteUri(id).toString(),
      text: text,
    );
  }

  @override
  Future<NoteStatus?> status(PoiReport report) async {
    final id = report.noteId;
    if (id == null) return null;
    try {
      final response = await _client.get(
        endpoints.noteJsonUri(id),
        headers: _readHeaders,
      ).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return null;
      final json = jsonDecode(response.body);
      final properties = json is Map ? json['properties'] : null;
      if (properties is! Map) return null;
      final comments = properties['comments'];
      String? last;
      if (comments is List) {
        for (final comment in comments) {
          if (comment is Map && comment['text'] is String) {
            final text = (comment['text'] as String).trim();
            if (text.isNotEmpty) last = text;
          }
        }
      }
      return NoteStatus(
        closed: properties['status'] == 'closed',
        closedAt: DateTime.tryParse(
          (properties['closed_at'] as String? ?? '').replaceFirst(
            ' UTC',
            'Z',
          ),
        )?.toUtc(),
        lastComment: last,
      );
    } catch (_) {
      return null;
    }
  }

  /// Die API antwortet je nach Aushandlung mit XML oder JSON; beide tragen
  /// die Kennung. Der erste Treffer ist die Notiz, nicht ein Kommentar.
  static int? _noteId(String body) {
    final json = _tryJson(body);
    if (json is Map) {
      final id = json['id'];
      if (id is int) return id;
      if (id is String) return int.tryParse(id);
      final properties = json['properties'];
      if (properties is Map && properties['id'] is int) {
        return properties['id'] as int;
      }
    }
    return int.tryParse(
      RegExp(r'<id>(\d+)</id>').firstMatch(body)?.group(1) ?? '',
    );
  }

  static Object? _tryJson(String body) {
    try {
      return jsonDecode(body);
    } on FormatException {
      return null;
    }
  }
}
