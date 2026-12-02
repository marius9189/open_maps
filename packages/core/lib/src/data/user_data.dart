import 'dart:convert';
import 'dart:typed_data';

import '../crypto/secret_box.dart';
import '../model/json_value.dart';
import '../model/place.dart';
import '../model/place_list.dart';
import '../model/poi_report.dart';
import '../review/identity_vault.dart';

/// Was der Export mitnimmt, ohne an eine Datei gebunden zu sein.
///
/// **Neue Nutzerdaten gehören hier hinein** – samt Lesen/Schreiben, Tests und
/// Import; siehe AGENTS.md, Abschnitt „Daten".
///
/// [UserDataDocument] ist das eine Dokument, das auch der spätere WebDAV-Sync
/// transportiert: Orte samt Grabsteinen, Listen, die Meldungen an OSM und die
/// Einstellungen, die auf ein anderes Gerät gehören. Kennung und veröffentlichte
/// Bewertungen bleiben draußen – die eine hat ihre eigene
/// `.mangrove-id`-Sicherung, die anderen sind bei Mangrove kanonisch und werden
/// über `kid` abgeglichen. Zugangsmittel (Mangrove-Passphrase, OSM-Token)
/// stehen grundsätzlich nicht im Dokument.
class UserDataDocument {
  const UserDataDocument({
    required this.exportedAt,
    this.places = const [],
    this.lists = const [],
    this.reports = const [],
    this.settings = const UserSettings(),
    this.identity,
  });

  static const format = 'open-maps-data';
  static const version = 1;

  final DateTime exportedAt;
  final List<Place> places;
  final List<PlaceList> lists;

  /// Was wohin gemeldet wurde: Typ, Text, OSM-Notiz und ihr Stand. Ohne diese
  /// Liste wüsste ein zweites Gerät nicht, welche Vorschläge unterwegs sind.
  final List<PoiReport> reports;
  final UserSettings settings;

  /// Der umhüllte Signaturschlüssel, so wie er in der Ablage liegt. Er ist
  /// bereits durch die Mangrove-Passphrase geschützt; die Export-Passphrase
  /// kommt als zweite Schicht darum. `null`, wenn das Gerät keinen hat.
  final Map<String, dynamic>? identity;

  Map<String, dynamic> toJson() => {
        'format': format,
        'version': version,
        'exportedAt': exportedAt.toUtc().toIso8601String(),
        'places': [for (final place in places) place.toJson()],
        'lists': [for (final list in lists) list.toJson()],
        'reports': [for (final report in reports) report.toJson()],
        'settings': settings.toJson(),
        if (identity != null) 'identity': identity,
      };

  /// `null`, wenn das kein Datenbestand dieser App ist. Einzelne unlesbare
  /// Zeilen werden übersprungen; der übrige Bestand bleibt brauchbar.
  static UserDataDocument? tryFromJson(Object? json) {
    if (json is! Map) return null;
    if (json['format'] != format || json['version'] != version) return null;

    final places = <Place>[];
    for (final row in listValue(json['places']) ?? const []) {
      final place = Place.tryFromJson(row);
      if (place != null) places.add(place);
    }
    final lists = <PlaceList>[];
    for (final row in listValue(json['lists']) ?? const []) {
      final list = PlaceList.tryFromJson(row);
      if (list != null) lists.add(list);
    }
    final reports = <PoiReport>[];
    for (final row in listValue(json['reports']) ?? const []) {
      final report = PoiReport.tryFromJson(row);
      if (report != null) reports.add(report);
    }

    final rawIdentity = mapValue(json['identity']);
    final identity = rawIdentity != null && IdentityVault.isVault(rawIdentity)
        ? rawIdentity.cast<String, dynamic>()
        : null;

    return UserDataDocument(
      exportedAt:
          DateTime.tryParse(stringValue(json['exportedAt']) ?? '')?.toUtc() ??
              epoch,
      places: places,
      lists: lists,
      reports: reports,
      settings:
          UserSettings.tryFromJson(json['settings']) ?? const UserSettings(),
      identity: identity,
    );
  }
}

/// Einstellungen, die mit dem Gerät wandern dürfen. Der Signaturschlüssel, das
/// OSM-Token und die veröffentlichten Bewertungen stehen bewusst nicht darunter.
class UserSettings {
  const UserSettings({
    this.locale,
    this.wikiNearby = true,
    this.wikiNameSearch = true,
    this.nickname,
    this.osmAskBeforeAnonymous = true,
    this.osmUsername,
    this.showReviewPoints = true,
    this.serviceOverrides,
  });

  /// Sprachcode; `null` folgt der Systemsprache.
  final String? locale;
  final bool wikiNearby;
  final bool wikiNameSearch;
  final String? nickname;

  /// Ob vor einer anonymen Meldung an OSM gefragt wird, ob man sich vorher
  /// anmelden möchte. „Nie mehr fragen" setzt das hier auf `false`; der
  /// Schalter in den Einstellungen holt es zurück.
  final bool osmAskBeforeAnonymous;

  /// Name des zuletzt verknüpften OSM-Kontos. Nur ein Hinweis: das Token ist
  /// ein Zugangsmittel und wandert nicht mit. Nach einem Import heißt es
  /// deshalb „bitte erneut anmelden", nicht „angemeldet".
  final String? osmUsername;

  /// Ob Bewertungspunkte auf der Karte erscheinen, auch wenn kein POI in OSM
  /// dazu existiert. Anzeige-Einstellung, keine Nutzerdaten im engeren Sinn –
  /// sie wandert trotzdem mit, damit ein zweites Gerät gleich aussieht.
  final bool showReviewPoints;

  /// Selbst eingestellte Adressen der fremden Dienste und des Kartenstils –
  /// nur die Abweichungen von der Vorgabe des Baus. Der Kern kennt die
  /// Schlüssel nicht, er reicht sie als Daten durch; geprüft und angewendet
  /// werden sie in der App.
  final Map<String, dynamic>? serviceOverrides;

  Map<String, dynamic> toJson() => {
        if (locale != null) 'locale': locale,
        'wikiNearby': wikiNearby,
        'wikiNameSearch': wikiNameSearch,
        if (nickname != null) 'nickname': nickname,
        'osmAskBeforeAnonymous': osmAskBeforeAnonymous,
        if (osmUsername != null) 'osmUsername': osmUsername,
        'showReviewPoints': showReviewPoints,
        if (serviceOverrides != null && serviceOverrides!.isNotEmpty)
          'services': serviceOverrides,
      };

  static UserSettings? tryFromJson(Object? json) {
    if (json is! Map) return null;
    final locale = stringValue(json['locale']);
    return UserSettings(
      locale: locale == null || locale.isEmpty ? null : locale,
      wikiNearby: boolValue(json['wikiNearby']) ?? true,
      wikiNameSearch: boolValue(json['wikiNameSearch']) ?? true,
      nickname: stringValue(json['nickname']),
      osmAskBeforeAnonymous:
          boolValue(json['osmAskBeforeAnonymous']) ?? true,
      osmUsername: stringValue(json['osmUsername']),
      showReviewPoints: boolValue(json['showReviewPoints']) ?? true,
      serviceOverrides: mapValue(json['services'])?.cast<String, dynamic>(),
    );
  }
}

/// Umschlag um [UserDataDocument]: entweder offenes JSON oder AES-256-GCM
/// hinter einer Passphrase.
///
/// Der Umschlag ist die Naht für den späteren WebDAV-Sync: dort wird dasselbe
/// Dokument mit einem aus der Identität abgeleiteten Schlüssel versiegelt,
/// ohne einen zweiten Bestandsaufbau zu schreiben.
class UserDataFile {
  const UserDataFile._();

  static const format = 'open-maps-data-file';
  static const version = 1;

  /// [passphrase] `null` schreibt offenes JSON. Sonst wie bei der
  /// Schlüsselsicherung: PBKDF2-HMAC-SHA256, AES-256-GCM, frische Salz- und
  /// IV-Werte pro Datei.
  static String encode(
    UserDataDocument document, {
    String? passphrase,
    int iterations = PassphraseCipher.defaultIterations,
  }) {
    if (passphrase == null) {
      return const JsonEncoder.withIndent('  ').convert({
        'format': format,
        'version': version,
        'encrypted': false,
        'data': document.toJson(),
      });
    }

    if (passphrase.length < PassphraseCipher.minPassphraseLength) {
      throw UserDataException(
        'Die Passphrase muss mindestens '
        '${PassphraseCipher.minPassphraseLength} Zeichen haben.',
      );
    }
    if (iterations < PassphraseCipher.minIterations ||
        iterations > PassphraseCipher.maxIterations) {
      throw UserDataException(
        'Ungültige Rundenzahl $iterations: erlaubt sind '
        '${PassphraseCipher.minIterations} bis '
        '${PassphraseCipher.maxIterations}.',
      );
    }

    final salt = PassphraseCipher.randomBytes(16);
    final key = PassphraseCipher.deriveKey(passphrase, salt, iterations);
    return _encodeEncrypted(
      document,
      key: key,
      kdf: 'pbkdf2-hmac-sha256',
      extra: {
        'iterations': iterations,
        'salt': base64.encode(salt),
      },
    );
  }

  /// Derselbe Umschlag mit einem fertigen Schlüssel – der Weg für den
  /// WebDAV-Sync, wo der Schlüssel aus der Identität kommt und keine
  /// Passphrase eingegeben wird.
  static String encodeWithKey(UserDataDocument document, Uint8List key) {
    _checkKey(key);
    return _encodeEncrypted(document, key: key, kdf: 'raw');
  }

  static String _encodeEncrypted(
    UserDataDocument document, {
    required Uint8List key,
    required String kdf,
    Map<String, Object> extra = const {},
  }) {
    final iv = PassphraseCipher.randomBytes(SecretBox.ivLength);
    final plain = utf8.encode(jsonEncode(document.toJson()));
    final sealed = SecretBox.seal(key: key, iv: iv, plain: plain);

    return const JsonEncoder.withIndent('  ').convert({
      'format': format,
      'version': version,
      'encrypted': true,
      'kdf': kdf,
      ...extra,
      'iv': base64.encode(iv),
      'data': base64.encode(sealed),
    });
  }

  /// Ob [text] nach einem verschlüsselten Umschlag aussieht. Nur eine
  /// Vorabfrage für die Oberfläche; entschieden wird beim Öffnen.
  static bool isEncrypted(String text) {
    final json = _parse(text);
    return json['encrypted'] == true;
  }

  /// Wirft [UserDataException] mit einer Meldung, die die Oberfläche zeigen
  /// kann. [passphrase] ist nur bei verschlüsselten Dateien nötig.
  static UserDataDocument decode(String text, {String? passphrase}) {
    final json = _parse(text);
    if (json['format'] != format || json['version'] != version) {
      throw UserDataException(
        'Das ist keine Datenexport-Datei dieser App.',
      );
    }

    final encrypted = json['encrypted'];
    if (encrypted is! bool) {
      throw UserDataException(
          'Der Umschlag nennt nicht, ob er verschlüsselt ist.');
    }

    if (!encrypted) {
      final document = UserDataDocument.tryFromJson(json['data']);
      if (document == null) {
        throw UserDataException(
            'Der Datenbestand in der Datei ist unbrauchbar.');
      }
      return document;
    }

    if (passphrase == null) {
      throw UserDataException(
        'Die Datei ist verschlüsselt. Dafür wird die Passphrase gebraucht.',
      );
    }
    final iterations = json['iterations'];
    if (iterations is! int) {
      throw UserDataException('Der Umschlag nennt keine Rundenzahl.');
    }
    if (iterations < PassphraseCipher.minIterations ||
        iterations > PassphraseCipher.maxIterations) {
      throw UserDataException(
        'Der Umschlag verlangt $iterations Runden; erlaubt sind '
        '${PassphraseCipher.minIterations} bis '
        '${PassphraseCipher.maxIterations}.',
      );
    }
    final salt = _decode(json['salt']);
    if (salt == null) {
      throw UserDataException('Der Umschlag ist unvollständig.');
    }
    if (salt.length != 16) {
      throw UserDataException('Der Umschlag ist beschädigt.');
    }

    final key = PassphraseCipher.deriveKey(passphrase, salt, iterations);
    return _open(json, key);
  }

  /// Öffnet einen mit [encodeWithKey] versiegelten Umschlag. Für den Sync,
  /// der seinen Schlüssel aus der Identität ableitet.
  static UserDataDocument decodeWithKey(String text, Uint8List key) {
    _checkKey(key);
    final json = _parse(text);
    if (json['format'] != format || json['version'] != version) {
      throw UserDataException('Das ist keine Datenexport-Datei dieser App.');
    }
    if (json['encrypted'] != true) {
      throw UserDataException('Die Datei ist nicht verschlüsselt.');
    }
    if (json['kdf'] != 'raw') {
      throw UserDataException(
        'Die Datei ist nicht mit einem Sync-Schlüssel verschlüsselt.',
      );
    }
    return _open(json, key);
  }

  /// Gemeinsamer Schluss beider Wege: IV und Chiffrat prüfen, öffnen, das
  /// Dokument lesen.
  static UserDataDocument _open(Map<String, dynamic> json, Uint8List key) {
    final iv = _decode(json['iv']);
    final sealed = _decode(json['data']);
    if (iv == null || sealed == null) {
      throw UserDataException('Der Umschlag ist unvollständig.');
    }
    if (iv.length != SecretBox.ivLength) {
      throw UserDataException('Der Umschlag ist beschädigt.');
    }

    final Uint8List plain;
    try {
      plain = SecretBox.open(key: key, iv: iv, sealed: sealed);
    } catch (_) {
      // Der Tag deckt das ganze Chiffrat ab: falscher Schlüssel und jede
      // Veränderung sehen von hier aus gleich aus.
      throw UserDataException(
        'Passphrase stimmt nicht, oder die Datei wurde verändert.',
      );
    }

    final Object? content;
    try {
      content = jsonDecode(utf8.decode(plain));
    } on FormatException {
      throw UserDataException(
          'Der entschlüsselte Datenbestand ist unbrauchbar.');
    }
    final document = UserDataDocument.tryFromJson(content);
    if (document == null) {
      throw UserDataException(
          'Der entschlüsselte Datenbestand ist unbrauchbar.');
    }
    return document;
  }

  static void _checkKey(Uint8List key) {
    if (key.length != SecretBox.keyLength) {
      throw UserDataException(
        'Der Schlüssel muss ${SecretBox.keyLength} Byte lang sein.',
      );
    }
  }

  static Map<String, dynamic> _parse(String text) {
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      throw UserDataException('Die Datei ist kein JSON.');
    }
    if (json is! Map) {
      throw UserDataException('Die Datei enthält keinen Datenbestand.');
    }
    return json.cast<String, dynamic>();
  }

  static Uint8List? _decode(Object? value) {
    if (value is! String) return null;
    try {
      return base64.decode(value);
    } on FormatException {
      return null;
    }
  }
}

/// Was ein Import übernehmen würde, ohne schon zu schreiben.
///
/// Regel: je Eintrag gewinnt die jüngere `updatedAt`; bei Gleichstand bleibt
/// der lokale Stand. Grabsteine sind gewöhnliche Einträge mit jüngerem Datum –
/// ein Löschen setzt sich also nur durch, wenn es neuer ist als die Fassung
/// auf diesem Gerät.
class UserDataMerge {
  const UserDataMerge({
    required this.places,
    required this.lists,
    required this.reports,
    required this.placesKept,
    required this.listsKept,
    required this.reportsKept,
    required this.placesAdded,
    required this.placesOverwritten,
    required this.listsAdded,
    required this.listsOverwritten,
    required this.reportsAdded,
    required this.reportsOverwritten,
  });

  /// Einträge, die geschrieben werden müssen.
  final List<Place> places;
  final List<PlaceList> lists;
  final List<PoiReport> reports;

  /// Einträge, bei denen der lokale Stand bleibt.
  final int placesKept;
  final int listsKept;
  final int reportsKept;

  /// Neu angelegte und ersetzte Einträge – getrennt, weil nur das Ersetzen
  /// eine Warnung vor dem Überschreiben verdient.
  final int placesAdded;
  final int placesOverwritten;
  final int listsAdded;
  final int listsOverwritten;
  final int reportsAdded;
  final int reportsOverwritten;

  factory UserDataMerge.of({
    required UserDataDocument incoming,
    required Iterable<Place> currentPlaces,
    required Iterable<PlaceList> currentLists,
    Iterable<PoiReport> currentReports = const [],
  }) {
    final knownPlaces = {for (final place in currentPlaces) place.id: place};
    final places = <Place>[];
    var placesKept = 0;
    var placesAdded = 0;
    var placesOverwritten = 0;
    for (final place in incoming.places) {
      final local = knownPlaces[place.id];
      if (local == null) {
        places.add(place);
        placesAdded++;
      } else if (place.updatedAt.isAfter(local.updatedAt)) {
        places.add(place);
        placesOverwritten++;
      } else {
        placesKept++;
      }
    }

    final knownLists = {for (final list in currentLists) list.id: list};
    final lists = <PlaceList>[];
    var listsKept = 0;
    var listsAdded = 0;
    var listsOverwritten = 0;
    for (final list in incoming.lists) {
      final local = knownLists[list.id];
      if (local == null) {
        lists.add(list);
        listsAdded++;
      } else if (list.updatedAt.isAfter(local.updatedAt)) {
        lists.add(list);
        listsOverwritten++;
      } else {
        listsKept++;
      }
    }

    // Meldungen: je Eintrag die jüngere Fassung. Zusätzlich über `noteId`
    // zusammenführen – dieselbe OSM-Notiz ist dieselbe Meldung, auch wenn ein
    // anderes Gerät sie unter eigener Kennung angelegt hat.
    final knownReports = {for (final report in currentReports) report.id: report};
    final byNoteId = <int, PoiReport>{};
    for (final report in currentReports) {
      final noteId = report.noteId;
      if (noteId != null) byNoteId[noteId] = report;
    }
    final reports = <PoiReport>[];
    var reportsKept = 0;
    var reportsAdded = 0;
    var reportsOverwritten = 0;
    for (final report in incoming.reports) {
      final local = knownReports[report.id] ??
          (report.noteId == null ? null : byNoteId[report.noteId]);
      if (local == null) {
        reports.add(report);
        reportsAdded++;
      } else if (report.updatedAt.isAfter(local.updatedAt)) {
        reports.add(report.copyWith(id: local.id));
        reportsOverwritten++;
      } else {
        reportsKept++;
      }
    }

    return UserDataMerge(
      places: places,
      lists: lists,
      reports: reports,
      placesKept: placesKept,
      listsKept: listsKept,
      reportsKept: reportsKept,
      placesAdded: placesAdded,
      placesOverwritten: placesOverwritten,
      listsAdded: listsAdded,
      listsOverwritten: listsOverwritten,
      reportsAdded: reportsAdded,
      reportsOverwritten: reportsOverwritten,
    );
  }
}

class UserDataException implements Exception {
  UserDataException(this.message);

  final String message;

  @override
  String toString() => message;
}
