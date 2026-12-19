import '../geo.dart';
import '../model/category.dart';

/// Ein Suchtreffer – Adresse oder POI. Die ID fehlt bei Fremdtreffern; sie
/// werden erst beim Merken zu einem [Place] mit eigener ULID.
class SearchResult {
  const SearchResult({
    required this.label,
    required this.point,
    this.subtitle,
    this.categoryId = 'other',
    this.source = 'photon',
    this.sourceRef,
    this.distanceMeters,
    this.kind,
    this.placeId,
    this.isAddress = false,
  });

  final String label;
  final String? subtitle;
  final GeoPoint point;
  final String categoryId;
  final String source;
  final String? sourceRef;
  final double? distanceMeters;

  /// Grobe Art des Treffers, z. B. `city`, `district`, `locality`, `house`.
  /// Bestimmt, wie weit ein aufgelöster Ortsname greift.
  final String? kind;

  /// Gesetzt, wenn der Treffer ein bereits gemerkter Ort ist. Dann führt der
  /// Weg direkt in dessen Details statt in einen neuen Entwurf.
  final String? placeId;

  /// Der Treffer ist eine Hausadresse aus der Adresssuche, kein POI. Dann darf
  /// das Detail-Blatt an dieser Stelle auch einen neuen OSM-Eintrag
  /// vorschlagen (etwa ein Geschäft im Haus).
  final bool isAddress;
}

/// Ergebnis einer Suche. [scopeLabel] sagt, worauf die Suche eingegrenzt
/// wurde („Linden"), damit die Oberfläche das anzeigen kann. [isAddress]
/// markiert eine Adresssuche, deren Treffer eine Hausadresse ist.
class SearchOutcome {
  const SearchOutcome(
    this.results, {
    this.scopeLabel,
    this.isAddress = false,
  });

  final List<SearchResult> results;
  final String? scopeLabel;
  final bool isAddress;

  bool get isScoped => scopeLabel != null;
}

/// Vereinheitlicht Suchtext für Vergleich und Abfrage. Großschreibung,
/// Umlaute, Akzente und Sonderzeichen zählen nicht: „Bull's“, „bull’s“ und
/// „bulls“ ergeben denselben Suchtext.
String normalizeSearchText(String input) {
  final folded = _fold(input.toLowerCase());
  return folded
      .replaceAll(RegExp("['’‘`´ʼ]"), '')
      .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
      .where((part) => part.isNotEmpty)
      .join(' ');
}

/// Eine aus dem Suchtext gelesene Adresse, etwa
/// „Am Marstall 19, 30159 Hannover“.
class SearchAddress {
  const SearchAddress({
    required this.street,
    required this.housenumber,
    this.postcode,
    this.city,
  });

  final String street;
  final String housenumber;
  final String? postcode;
  final String? city;

  /// Die Adresse als Zeile, wie sie in der Trefferliste stehen soll.
  String get label => '$street $housenumber';
}

/// Hausnummer: 1–3 Ziffern, optional Buchstabe oder Bereich („19“, „19a“,
/// „19-21“). Fünfstellige Zahlen sind Postleitzahlen, keine Hausnummern.
final _houseNumberPattern =
    RegExp(r'^\d{1,3}[a-zA-Z]?(?:[-/]\d{1,3}[a-zA-Z]?)?$');

/// Postleitzahl: vierstellig (AT/CH) oder fünfstellig (DE).
final _postcodePattern = RegExp(r'^\d{4,5}$');

List<String> _addressWords(String text) =>
    text.split(RegExp(r'\s+')).where((word) => word.isNotEmpty).toList();

bool _isHouseNumber(String word) => _houseNumberPattern.hasMatch(word);

bool _isPostcode(String word) => _postcodePattern.hasMatch(word);

/// Erkennt eine Adresse im Suchtext und zerlegt sie in Straße, Hausnummer,
/// Postleitzahl und Ort. Liefert `null`, wenn keine Hausnummer vorkommt:
/// „Apotheke Linden“ und „30159 Hannover“ sind keine Adresse.
///
/// Verstanden werden die üblichen Schreibweisen, mit und ohne Komma und in
/// beliebiger Reihenfolge von Ort und Straße:
/// `Am Marstall 19, 30159 Hannover`, `Am Marstall 19 30159 Hannover`,
/// `Hannover, Am Marstall 19`.
SearchAddress? parseSearchAddress(String query) {
  final trimmed = query.trim();
  if (trimmed.isEmpty) return null;

  final segments = trimmed
      .split(',')
      .map((segment) => segment.trim())
      .where((segment) => segment.isNotEmpty)
      .toList();

  // Das Segment mit der Hausnummer trägt die Straße. Ohne Hausnummer ist es
  // keine Adresse.
  var streetIndex = -1;
  for (var i = 0; i < segments.length; i++) {
    if (_addressWords(segments[i]).any(_isHouseNumber)) {
      streetIndex = i;
      break;
    }
  }
  if (streetIndex < 0) return null;

  final streetWords = _addressWords(segments[streetIndex]);
  final numberIndex = streetWords.indexWhere(_isHouseNumber);
  // Vor der Hausnummer muss ein Straßenname stehen.
  if (numberIndex == 0) return null;
  final street = streetWords
      .sublist(0, numberIndex)
      .where((word) => !_isPostcode(word))
      .join(' ');
  if (street.isEmpty) return null;

  String? postcode;
  String? city;

  void readPlace(List<String> words) {
    if (words.isEmpty) return;
    if (_isPostcode(words.first)) {
      postcode ??= words.first;
      final rest = words.sublist(1).join(' ');
      if (rest.isNotEmpty) city ??= rest;
    } else {
      city ??= words.join(' ');
    }
  }

  // Rest hinter der Hausnummer im Straßensegment:
  // „Am Marstall 19 30159 Hannover“.
  readPlace(streetWords.sublist(numberIndex + 1));

  // Weitere Kommateile, egal ob vor oder hinter der Straße:
  // „Hannover, Am Marstall 19“ und „Am Marstall 19, 30159 Hannover“.
  for (var i = 0; i < segments.length; i++) {
    if (i == streetIndex) continue;
    readPlace(_addressWords(segments[i]));
  }

  return SearchAddress(
    street: street,
    housenumber: streetWords[numberIndex],
    postcode: postcode,
    city: city,
  );
}

/// Wörter, die dasselbe meinen. Der Adapter fragt je Variante einzeln an,
/// weil die Suche keine ODER-Abfrage kennt; ein Treffer zählt, wenn eine
/// beliebige Variante passt. Nur ganze Wörter, dafür symmetrisch: „unisport"
/// findet auch „hochschulsport" und umgekehrt.
const searchSynonyms = <List<String>>[
  // Hochschule und Sport.
  ['hochschulsport', 'unisport', 'universitatssport'],
  ['fitnessstudio', 'fitnesscenter', 'gym', 'kraftstudio'],
  ['schwimmbad', 'freibad', 'hallenbad', 'piscine', 'pool'],
  ['sportplatz', 'sportanlage', 'sportzentrum', 'sporthalle'],
  ['stadion', 'arena', 'stadium'],
  ['spielplatz', 'kinderspielplatz', 'playground', 'abenteuerspielplatz'],
  ['park', 'stadtpark', 'volkspark', 'kurpark', 'landschaftspark'],
  ['tierpark', 'tiergarten', 'zoo', 'zoopark'],

  // Gesundheit und Notfall.
  ['krankenhaus', 'klinikum', 'hospital', 'hopital', 'klinik'],
  ['arzt', 'hausarzt', 'arztpraxis', 'doctor', 'medecin'],
  ['zahnarzt', 'zahnarztpraxis', 'dentist', 'dentiste'],
  ['apotheke', 'apotheken', 'pharmacy', 'pharmacie', 'farmacia'],
  ['tierarzt', 'tierklinik', 'veterinarian', 'tierärztin'],
  ['polizei', 'polizeiwache', 'police', 'policia', 'polizeirevier'],
  ['friedhof', 'cemetery', 'graveyard', 'begräbnisstätte'],

  // Verkehr.
  ['bahnhof', 'gare', 'stazione', 'estacion'],
  ['hbf', 'hauptbahnhof'],
  ['flughafen', 'airport', 'aeroport', 'aeropuerto'],
  ['parkplatz', 'parkhaus', 'parking', 'carpark'],
  ['geldautomat', 'bankautomat', 'atm', 'bankomat'],

  // Einkaufen und Versorgung.
  ['supermarkt', 'supermarket', 'supermarche', 'supermercado'],
  ['bäckerei', 'bäcker', 'bakery', 'boulangerie'],
  ['metzgerei', 'fleischerei', 'butcher', 'boucherie'],
  ['buchhandlung', 'buchladen', 'bookstore', 'bookshop'],
  ['florist', 'blumenladen', 'gärtnerei', 'floristik'],
  ['markt', 'wochenmarkt', 'bauernmarkt', 'marktplatz', 'market'],
  ['post', 'postamt', 'poste', 'postfiliale'],
  ['friseur', 'friseursalon', 'coiffeur', 'hairdresser', 'frisör'],
  ['wäscherei', 'waschsalon', 'reinigung', 'laundry'],

  // Essen, Freizeit und Kultur.
  ['restaurant', 'gaststätte', 'gasthaus', 'gasthof', 'wirtshaus'],
  ['cafe', 'kaffeehaus', 'kaffeestube', 'cafeteria', 'espressobar'],
  ['freizeitpark', 'vergnügungspark', 'erlebnispark', 'themepark'],
  ['kino', 'cinema', 'kinocenter', 'filmtheater'],
  ['theater', 'theatre', 'bühne', 'schauspielhaus', 'oper'],
  ['museum', 'musee', 'museo', 'museen'],
  ['aussichtspunkt', 'aussichtsturm', 'viewpoint', 'lookout', 'panorama'],
  ['messegelände', 'messe', 'expo', 'fairground'],
  ['schloss', 'burg', 'palast', 'castle'],
  ['denkmal', 'mahnmal', 'gedenkstätte', 'monument'],

  // Unterkunft.
  ['pension', 'gästehaus', 'hostel', 'guesthouse', 'jugendherberge'],
  ['ferienwohnung', 'ferienhaus', 'apartment', 'appartement', 'fewo'],
  ['campingplatz', 'zeltplatz', 'camping', 'campsite', 'campground'],

  // Bildung, Verwaltung und Religion.
  ['bibliothek', 'bücherei', 'library', 'mediathek'],
  ['schule', 'school', 'ecole'],
  ['kindergarten', 'kita', 'krippe', 'preschool', 'daycare'],
  ['universität', 'uni', 'hochschule', 'university', 'college'],
  ['volkshochschule', 'vhs'],
  ['rathaus', 'stadtverwaltung', 'townhall', 'mairie', 'bürgeramt'],
  ['kirche', 'kirchengemeinde', 'church', 'pfarrei', 'eglise'],
];

/// Höchstens so viele Fassungen je Suche; jede kostet eine Anfrage.
const _maxSearchVariants = 4;

/// Der Suchtext selbst und seine Synonymfassungen, ohne Doppelte.
/// „hochschulsport göttingen" ergibt hier auch „unisport göttingen".
List<String> searchVariants(String query) {
  final text = normalizeSearchText(query);
  if (text.isEmpty) return const [];
  final words = text.split(' ');
  final out = <String>[text];
  for (final group in searchSynonyms) {
    for (final term in group) {
      final needle = normalizeSearchText(term);
      if (!words.contains(needle)) continue;
      for (final other in group) {
        final replacement = normalizeSearchText(other);
        if (replacement.isEmpty || replacement == needle) continue;
        final variant = [
          for (final word in words) word == needle ? replacement : word,
        ].join(' ');
        if (out.contains(variant)) continue;
        out.add(variant);
        if (out.length >= _maxSearchVariants) return out;
      }
    }
  }
  return out;
}

String _fold(String input) {
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    switch (String.fromCharCode(rune)) {
      case 'ä':
        buffer.write('a');
      case 'ö':
        buffer.write('o');
      case 'ü':
        buffer.write('u');
      case 'ß':
        buffer.write('ss');
      case 'æ':
        buffer.write('ae');
      case 'œ':
        buffer.write('oe');
      case 'é' || 'è' || 'ê' || 'ë':
        buffer.write('e');
      case 'á' || 'à' || 'â' || 'ã' || 'å':
        buffer.write('a');
      case 'ó' || 'ò' || 'ô' || 'õ' || 'ø':
        buffer.write('o');
      case 'í' || 'ì' || 'î' || 'ï':
        buffer.write('i');
      case 'ú' || 'ù' || 'û':
        buffer.write('u');
      case 'ç':
        buffer.write('c');
      case 'ñ':
        buffer.write('n');
      case 'ý' || 'ÿ':
        buffer.write('y');
      case 'š':
        buffer.write('s');
      case 'ž':
        buffer.write('z');
      case 'č':
        buffer.write('c');
      case 'ł':
        buffer.write('l');
      case 'đ':
        buffer.write('d');
      // Tschechisch, Polnisch, Ungarisch, Rumänisch.
      case 'ř':
        buffer.write('r');
      case 'ě':
        buffer.write('e');
      case 'ů':
        buffer.write('u');
      case 'ď':
        buffer.write('d');
      case 'ť':
        buffer.write('t');
      case 'ň':
        buffer.write('n');
      case 'ą':
        buffer.write('a');
      case 'ę':
        buffer.write('e');
      case 'ś':
        buffer.write('s');
      case 'ć':
        buffer.write('c');
      case 'ź' || 'ż':
        buffer.write('z');
      case 'ń':
        buffer.write('n');
      case 'ĺ' || 'ľ':
        buffer.write('l');
      case 'ő':
        buffer.write('o');
      case 'ű':
        buffer.write('u');
      case 'ș':
        buffer.write('s');
      case 'ț':
        buffer.write('t');
      case 'ă':
        buffer.write('a');
      default:
        buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}

/// Sucht Kategorien zu einem Suchtext. Berücksichtigt das sichtbare Label
/// (über [label], in der Sprache der Oberfläche), die ID und
/// [categoryAliases]; Präfixe und Wortanfänge reichen.
List<PlaceCategory> matchCategories(
  String query, {
  int limit = 5,
  String Function(String categoryId)? label,
}) {
  final needle = normalizeSearchText(query);
  if (needle.length < 2) return const [];

  final matches = <_CategoryMatch>[];
  for (final category in placeCategories) {
    if (category.id == 'other') continue;
    final terms = <String>{
      if (label != null) label(category.id),
      category.id.replaceAll('_', ' '),
      ...?categoryAliases[category.id],
    };
    var best = 99;
    for (final term in terms) {
      final value = normalizeSearchText(term);
      if (value.isEmpty) continue;
      if (value == needle) {
        best = 0;
        break;
      }
      if (value.startsWith(needle)) {
        if (best > 1) best = 1;
      } else if (!needle.contains(' ') &&
          needle.length >= 4 &&
          needle.startsWith(value) &&
          best > 2) {
        best = 2;
      }
    }
    if (best < 99) matches.add(_CategoryMatch(category, best));
  }

  matches.sort((a, b) {
    if (a.score != b.score) return a.score.compareTo(b.score);
    final left = label?.call(a.category.id) ?? a.category.id;
    final right = label?.call(b.category.id) ?? b.category.id;
    return left.toLowerCase().compareTo(right.toLowerCase());
  });
  return matches
      .take(limit)
      .map((match) => match.category)
      .toList(growable: false);
}

class _CategoryMatch {
  const _CategoryMatch(this.category, this.score);

  final PlaceCategory category;
  final int score;
}

/// Suche; die App sieht nur diese Schnittstelle.
abstract interface class SearchProvider {
  Future<SearchOutcome> search(
    String query, {
    GeoPoint? near,
    int limit = 10,
    GeoBounds? within,
    List<String>? tags,
  });
}

/// Kategoriensuche über OSM-Tags im Umkreis oder Kartenausschnitt.
abstract interface class CategorySearchProvider {
  Future<List<SearchResult>> searchCategory(
    String categoryId, {
    GeoPoint? near,
    int limit = 30,
    GeoBounds? within,
  });
}

/// Dieselbe Stelle, derselbe Name: nur einmal zeigen. Quellen liefern Ort und
/// Grenzobjekt getrennt; bis 150 m Abstand gilt als derselbe Punkt. Die
/// Reihenfolge der Eingabe bleibt erhalten.
List<SearchResult> dedupeSearchResults(List<SearchResult> sorted) {
  final kept = <SearchResult>[];
  for (final result in sorted) {
    final name = normalizeSearchText(result.label);
    final duplicate = kept.any(
      (other) =>
          normalizeSearchText(other.label) == name &&
          distanceMeters(other.point, result.point) < 150,
    );
    if (!duplicate) kept.add(result);
  }
  return kept;
}
