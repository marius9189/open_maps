import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../storage/settings_store.dart';

/// Die eigenen veröffentlichten Bewertungen, nach Subjekt geordnet.
///
/// Getrennt von der privaten Bewertung am Ort: dort stehen Sterne und Notiz für
/// einen selbst, hier die Kennung und der zuletzt eingereichte Inhalt bei
/// Mangrove. Keine der beiden Seiten überschreibt die andere.
///
/// Ein `ChangeNotifier`: die App bekommt so mit, wenn sich der Bestand ändert
/// (veröffentlichen, ändern, löschen, abgleichen), und lädt sichtbare Listen
/// neu. Wer hier schreibt, muss nichts weiter melden.
class PublishedReviewStore extends ChangeNotifier {
  PublishedReviewStore(this._settings);

  static const storageKey = 'mangrove.published';

  /// Beschädigte Ablage: sie bleibt hier liegen, statt beim nächsten Schreiben
  /// überschrieben zu werden.
  static const brokenKey = 'mangrove.published.broken';

  final SettingsStore _settings;
  final Map<String, PublishedReview> _bySubject = {};

  Future<void> load() async {
    final raw = await _settings.read(storageKey);
    if (raw == null || raw.isEmpty) return;
    final Object? data;
    try {
      data = jsonDecode(raw);
    } on FormatException {
      // Beschädigte Ablage: lieber leer starten als die App blockieren – aber
      // die Rohdaten zur Seite legen, sonst überschreibt der nächste Schreibweg
      // sie mit einer leeren Map.
      await _settings.write(brokenKey, raw);
      return;
    }
    if (data is! Map) return;
    for (final entry in data.entries) {
      try {
        final review = PublishedReview.tryFromJson(entry.value);
        if (review != null) _bySubject[entry.key.toString()] = review;
      } on TypeError {
        // Eine falsch typisierte Zeile kostet diese Bewertung, nicht den
        // ganzen Bestand.
      }
    }
  }

  PublishedReview? forSubject(String subject) => _bySubject[subject];

  /// Die eigene Bewertung an dieser Stelle, auch wenn ihr Subjekt anders
  /// geschrieben ist: normalisierter Name und Nähe entscheiden. Fängt
  /// Bewertungen, die vor der gemeinsamen Subjekt-Auflösung unter einem
  /// Kachel-Punkt oder einer anderen Schreibweise veröffentlicht wurden.
  ///
  /// Ein abweichender Name muss enger liegen (60 % von [withinMeters]):
  /// „REWE" und „REWE City" sollen nicht zwei benachbarte Filialen
  /// zusammenziehen.
  PublishedReview? forPlace(
    GeoPoint point,
    String name, {
    double withinMeters = 50,
  }) {
    final needle = normalizeSearchText(name);
    if (needle.isEmpty) return null;
    PublishedReview? best;
    var bestDistance = double.infinity;
    for (final record in _bySubject.values) {
      if (record.isDeleted) continue;
      final geo = GeoUri.tryParse(record.subject);
      final reviewName = geo?.query?.trim();
      if (geo == null || reviewName == null || reviewName.isEmpty) continue;
      final exact = normalizeSearchText(reviewName) == needle;
      if (!exact && !namesLikelySamePlace(reviewName, name)) continue;
      final distance = distanceMeters(point, GeoPoint(geo.lat, geo.lon));
      if (distance >= (exact ? withinMeters : withinMeters * 0.6)) continue;
      if (distance < bestDistance) {
        best = record;
        bestDistance = distance;
      }
    }
    return best;
  }

  /// Alle bekannten Bewertungen, nach Subjekt.
  Iterable<PublishedReview> get all => _bySubject.values;

  /// Wie viele nicht gelöschte Bewertungen diese ID signiert hat.
  int countFor(String? fingerprint) => _bySubject.values
      .where((review) => !review.isDeleted && review.identity == fingerprint)
      .length;

  /// Einträge aus der Zeit vor den mehreren IDs gehören zur damals einzigen,
  /// also zur ältesten ID. Einmalig nachtragen, damit die Zählung stimmt und
  /// Bearbeiten die richtige ID wählt.
  Future<void> adoptLegacy(String? fingerprint) async {
    if (fingerprint == null) return;
    var changed = false;
    for (final entry in _bySubject.entries.toList()) {
      if (entry.value.identity != null) continue;
      _bySubject[entry.key] = entry.value.copyWith(identity: fingerprint);
      changed = true;
    }
    if (changed) await _write();
  }

  /// Abgeglichener Bestand: was bei Mangrove steht, gewinnt; eigene Zeiten
  /// bleiben erhalten, wo es dieselbe Bewertung ist (der Server kennt nur die
  /// jüngste Fassung, nicht die erste Veröffentlichung). [deletions] markiert
  /// Bewertungen, die dort gelöscht wurden – mehr ist von ihnen nicht zu
  /// erfahren, weil Mangrove sie aus den Listen nimmt.
  ///
  /// [identity] ist die ID, deren Bewertungen gerade geholt wurden. Sie wird
  /// an jedem Eintrag vermerkt; nur so weiß die App später, welcher Schlüssel
  /// ihn ändern darf.
  ///
  /// Gibt zurück, wie viele Einträge angefasst wurden.
  Future<int> syncFrom({
    required Iterable<Review> reviews,
    required Map<String, DateTime> deletions,
    String? identity,
  }) async {
    var touched = 0;

    for (final review in reviews) {
      final existing = _bySubject[review.subject];
      final same = existing != null && existing.signature == review.id;
      final record = PublishedReview(
        subject: review.subject,
        signature: review.id,
        rating: review.rating.round(),
        opinion: review.opinion,
        images: review.images,
        publishedAt: same ? existing.publishedAt : review.createdAt,
        editedAt: same ? existing.editedAt : null,
        identity: identity ?? existing?.identity,
      );
      if (same &&
          existing.differsFrom(
            rating: record.rating,
            opinion: record.opinion,
            images: record.images,
          )) {
        // Inhalt geändert, seit wir ihn zuletzt gesehen haben: die Uhr der
        // Bewertung wandert mit, die der Veröffentlichung bleibt.
        _bySubject[review.subject] = record.copyWith(
          editedAt: DateTime.now().toUtc(),
        );
      } else {
        _bySubject[review.subject] = record;
      }
      touched++;
    }

    for (final entry in deletions.entries) {
      for (final record in _bySubject.values.toList()) {
        if (record.signature != entry.key || record.isDeleted) continue;
        _bySubject[record.subject] = record.copyWith(
          deletedAt: entry.value,
          identity: record.identity ?? identity,
        );
        touched++;
      }
    }

    if (touched > 0) await _write();
    return touched;
  }

  /// Alles vergessen. Nach einem Schlüsselwechsel sind die alten Signaturen
  /// wertlos: Mangrove ordnet sie einem anderen Schlüssel zu, Ändern und
  /// Löschen würde abgelehnt.
  Future<void> clear() async {
    _bySubject.clear();
    await _settings.write(storageKey, '');
    notifyListeners();
  }

  /// Die Bewertungen vergessen, die [fingerprint] signiert hat. Nach dem
  /// Entfernen der ID sind ihre Signaturen hier wertlos – Ändern und Löschen
  /// würde Mangrove ablehnen –, deshalb sollen sie auch nicht mehr in „Meine
  /// Orte" stehen. Bei Mangrove bleiben sie; kehrt die ID über eine Sicherung
  /// zurück, holt ein Abgleich sie wieder.
  Future<void> forget(String? fingerprint) async {
    if (fingerprint == null) return;
    final before = _bySubject.length;
    _bySubject.removeWhere((_, review) => review.identity == fingerprint);
    if (_bySubject.length != before) await _write();
  }

  Future<void> save(PublishedReview review) async {
    _bySubject[review.subject] = review;
    await _write();
  }

  Future<void> _write() async {
    await _settings.write(
      storageKey,
      jsonEncode({
        for (final entry in _bySubject.entries) entry.key: entry.value.toJson(),
      }),
    );
    notifyListeners();
  }
}
